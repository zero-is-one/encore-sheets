import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../core/storage/app_storage.dart';
import '../../core/storage/backup.dart';

/// How the library syncs.
enum SyncMethod { nearby, webDav, iCloud }

/// Sync settings and state (`sync.json`): the method, the WebDAV folder,
/// what syncs, and when it last synced.
class SyncSettings extends ChangeNotifier {
  SyncSettings._() {
    final j = AppStorage.read('sync') ?? const {};
    method = SyncMethod.values.asNameMap()[j['method']] ?? SyncMethod.webDav;
    server = j['server'] as String? ?? '';
    folder = j['folder'] as String? ?? '/Encore Sheets';
    user = j['user'] as String? ?? '';
    password = j['password'] as String? ?? '';
    scores = j['scores'] as bool? ?? true;
    lastSync = DateTime.tryParse(j['lastSync'] as String? ?? '');
    lastStamp = j['lastStamp'] as int? ?? 0;
  }

  static final shared = SyncSettings._();

  late SyncMethod method;
  late String server;
  late String folder;
  late String user;
  late String password;

  /// Send the score PDFs (off: details, setlists and marks only).
  late bool scores;
  DateTime? lastSync;

  /// The library's change stamp at the last sync.
  late int lastStamp;

  void update(VoidCallback change) {
    change();
    AppStorage.write('sync', {
      'method': method.name,
      'server': server,
      'folder': folder,
      'user': user,
      'password': password,
      'scores': scores,
      'lastSync': lastSync?.toIso8601String(),
      'lastStamp': lastStamp,
    });
    notifyListeners();
  }
}

/// What a sync did.
enum SyncResult { uploaded, downloaded, upToDate }

/// Ink and settings stay on each device.
bool _local(String relative) =>
    relative == 'prefs.json' ||
    relative == 'sync.json' ||
    relative == 'backup.json' ||
    relative.startsWith('ink/');

/// When the library (anything that syncs) last changed, in ms.
int libraryStamp() {
  final root = AppStorage.root;
  if (root == null) return 0;
  var newest = 0;
  for (final e in root.listSync(recursive: true)) {
    if (e is! File) continue;
    final rel = e.path
        .substring(root.path.length + 1)
        .replaceAll(Platform.pathSeparator, '/');
    if (_local(rel)) continue;
    final t = e.lastModifiedSync().millisecondsSinceEpoch;
    if (t > newest) newest = t;
  }
  return newest;
}

/// A WebDAV folder holding `encore-library.zip` and `encore-sync.json`.
class WebDav {
  WebDav(this.s);

  final SyncSettings s;

  Uri _uri(String name) {
    final base = s.server.trim().replaceAll(RegExp(r'/+$'), '');
    final dir = s.folder.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    final path = [
      if (dir.isNotEmpty) dir,
      if (name.isNotEmpty) name,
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
    final streamed = await r.send().timeout(const Duration(seconds: 60));
    return http.Response.fromStream(streamed);
  }

  /// Checks the server answers and the folder exists (making it if not).
  Future<String> test() async {
    if (s.server.trim().isEmpty) {
      throw const FormatException('Enter the server address');
    }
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

  Future<Map<String, Object?>?> _info() async {
    final r = await _send('GET', _uri('encore-sync.json'));
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) {
      throw HttpException('Reading the sync file failed (${r.statusCode})');
    }
    return (jsonDecode(utf8.decode(r.bodyBytes)) as Map).cast();
  }

  /// Syncs: the side that changed since the last sync wins; when both did,
  /// the newer one does. Downloading keeps a snapshot first.
  Future<SyncResult> sync() async {
    await test();
    final remote = await _info();
    final remoteStamp = remote?['stamp'] as int? ?? 0;
    final local = libraryStamp();
    final localChanged = local > s.lastStamp;
    final remoteChanged = remoteStamp > s.lastStamp;
    final download = remoteChanged && (!localChanged || remoteStamp > local);
    if (download) {
      final r = await _send('GET', _uri('encore-library.zip'));
      if (r.statusCode >= 300) {
        throw HttpException('Download failed (${r.statusCode})');
      }
      await Backups.restore(
        Uint8List.fromList(r.bodyBytes),
        settings: false,
        keep: _local,
      );
      s.update(() {
        s.lastStamp = libraryStamp();
        s.lastSync = DateTime.now();
      });
      return SyncResult.downloaded;
    }
    if (!localChanged && remote != null) {
      s.update(() => s.lastSync = DateTime.now());
      return SyncResult.upToDate;
    }
    final zip = await Backups.create(
      full: s.scores,
      include: (r) => !_local(r),
      record: false,
    );
    final put = await _send('PUT', _uri('encore-library.zip'), body: zip);
    if (put.statusCode >= 300) {
      throw HttpException('Upload failed (${put.statusCode})');
    }
    final info = utf8.encode(
      jsonEncode({
        'stamp': local,
        'device': Platform.localHostname,
        'at': DateTime.now().toIso8601String(),
      }),
    );
    final put2 = await _send(
      'PUT',
      _uri('encore-sync.json'),
      body: info,
      headers: {'Content-Type': 'application/json'},
    );
    if (put2.statusCode >= 300) {
      throw HttpException('Upload failed (${put2.statusCode})');
    }
    s.update(() {
      s.lastStamp = local;
      s.lastSync = DateTime.now();
    });
    return SyncResult.uploaded;
  }
}
