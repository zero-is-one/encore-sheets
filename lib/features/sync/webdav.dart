import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'legacy_remote.dart';
import 'library_merge.dart';
import 'sync_run.dart';
import 'sync_settings.dart';
import 'sync_state.dart';

/// A WebDAV folder holding the synced library: `encore-manifest.json`
/// (every score and setlist by uid, see [SyncManifest]) and each score's
/// PDF as `pdfs/<uid>.pdf`. A folder an older version synced
/// (`encore-library.zip`) is migrated on the first sync.
class WebDav extends SyncPeer {
  WebDav(this.s);

  final SyncSettings s;

  static const manifestName = 'encore-manifest.json';

  /// PDFs read from an older version's zip, by uid.
  Map<String, Uint8List> _legacyPdfs = const {};
  bool _pdfFolderReady = false;

  /// Set when reading the folder found something worth telling.
  String? note;

  Uri _uri(String name) {
    final base = s.server.trim().replaceAll(RegExp(r'/+$'), '');
    final dir = s.folder.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    final path = [
      if (dir.isNotEmpty) ...dir.split('/'),
      if (name.isNotEmpty) ...name.split('/'),
    ].map(Uri.encodeComponent).join('/');
    return Uri.parse('$base/$path${name.isEmpty ? '/' : ''}');
  }

  Map<String, String> get _auth => s.user.isEmpty
      ? const {}
      : {
          'Authorization':
              'Basic ${base64.encode(utf8.encode('${s.user}:${s.password}'))}',
        };

  Future<http.Response> _send(
    String method,
    Uri uri, {
    List<int>? body,
    Map<String, String>? headers,
  }) async {
    final r = http.Request(method, uri)
      ..headers.addAll({..._auth, ...?headers});
    if (body != null) r.bodyBytes = body;
    final streamed = await r.send().timeout(const Duration(seconds: 120));
    return http.Response.fromStream(streamed);
  }

  /// Checks the server answers and the folder exists (making it if not).
  Future<String> test() async {
    if (s.server.trim().isEmpty) {
      throw const FormatException('Enter the server address');
    }
    await s.ready;
    final r = await _send('PROPFIND', _uri(''), headers: {'Depth': '0'});
    if (r.statusCode == 401) {
      throw const HttpException('The server refused the user name or password');
    }
    if (r.statusCode == 404) {
      final made = await _send('MKCOL', _uri(''));
      if (made.statusCode >= 300) {
        throw HttpException('Could not make the folder (${made.statusCode})');
      }
      return 'Connected · folder created';
    }
    if (r.statusCode >= 300) {
      throw HttpException('The server answered ${r.statusCode}');
    }
    return 'Connected';
  }

  Future<Uint8List?> _get(String name) async {
    final r = await _send('GET', _uri(name));
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) {
      throw HttpException('Reading $name failed (${r.statusCode})');
    }
    return r.bodyBytes;
  }

  Future<void> _put(String name, List<int> body, String type) async {
    final r = await _send(
      'PUT',
      _uri(name),
      body: body,
      headers: {'Content-Type': type},
    );
    if (r.statusCode >= 300) {
      throw HttpException('Uploading $name failed (${r.statusCode})');
    }
  }

  @override
  bool get writable => true;

  @override
  bool get mustWrite => _migrating;
  bool _migrating = false;

  @override
  Future<SyncManifest?> readManifest() async {
    await test();
    final m = await _get(manifestName);
    if (m != null) {
      final j = (jsonDecode(utf8.decode(m)) as Map).cast<String, Object?>();
      if (j['format'] != SyncManifest.format ||
          (j['version'] as int? ?? 0) > SyncManifest.version) {
        throw const FormatException(
          'The folder was synced by a newer version of Encore: update the '
          'app on this device',
        );
      }
      return SyncManifest.fromJson(j);
    }
    return _readLegacy();
  }

  /// An older version's whole-library zip, as a manifest; null if there
  /// is none (a new folder), or it can't be read (started afresh).
  Future<SyncManifest?> _readLegacy() async {
    final info = await _get('encore-sync.json');
    if (info == null) return null;
    try {
      final j = (jsonDecode(utf8.decode(info)) as Map).cast<String, Object?>();
      final stamp = j['stamp'] as int? ?? 0;
      final zip = await _get('encore-library.zip');
      if (zip == null) throw const FormatException('No library zip');
      final legacy = legacyManifest(
        zip,
        DateTime.fromMillisecondsSinceEpoch(stamp, isUtc: true),
      );
      _legacyPdfs = legacy.pdfs;
      _migrating = true;
      note = 'The folder\'s older sync was brought up to date';
      return legacy.manifest;
    } on Object {
      note =
          'The folder\'s older sync couldn\'t be read, so it started afresh '
          '(the old files are left as they were)';
      return null;
    }
  }

  @override
  Future<Uint8List> readPdf(String uid) async {
    if (_legacyPdfs[uid] case final b?) return b;
    final b = await _get('pdfs/$uid.pdf');
    if (b == null) throw HttpException('The folder is missing a PDF ($uid)');
    return b;
  }

  @override
  Future<void> writePdf(String uid, Uint8List bytes) async {
    if (!_pdfFolderReady) {
      final r = await _send('MKCOL', _uri('pdfs'));
      // 405: it exists already.
      if (r.statusCode >= 300 && r.statusCode != 405) {
        throw HttpException('Could not make the PDF folder (${r.statusCode})');
      }
      _pdfFolderReady = true;
    }
    await _put('pdfs/$uid.pdf', bytes, 'application/pdf');
  }

  @override
  Future<void> writeManifest(SyncManifest m) async {
    // PDFs still only inside an older version's zip move out first.
    for (final e in _legacyPdfs.entries) {
      if (m.scores[e.key]?.pdf == SyncState.hashOf(e.value)) {
        await writePdf(e.key, e.value);
      }
    }
    _legacyPdfs = const {};
    final body = utf8.encode(
      jsonEncode({
        ...m.toJson(),
        'device': Platform.localHostname,
        'at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    await _put(manifestName, body, 'application/json');
  }

  /// Syncs this library with the folder.
  Future<SyncReport> sync() async {
    final r = await runSync(this, sendPdfs: s.scores);
    s.update(() => s.lastSync = DateTime.now());
    return note == null
        ? r
        : SyncReport(received: r.received, sent: r.sent, note: note);
  }
}
