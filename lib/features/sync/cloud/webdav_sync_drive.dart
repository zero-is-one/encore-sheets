import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../../../core/net/moving_send.dart';
import '../../import/cloud/webdav_drive.dart';
import 'sync_drive.dart';

/// A sync folder on a WebDAV server (Nextcloud, ownCloud, a NAS…).
/// Conditional writes use ETags (`If-Match`, `If-None-Match: *`); on a
/// server without usable ones, a file's rev is its content ([_contentRev])
/// and it's read again just before it's written.
class WebDavSyncDrive extends SyncDrive {
  WebDavSyncDrive({
    required String server,
    required String folder,
    this.user = '',
    this.password = '',
    http.Client? client,
  }) : _base = _folderUri(server, folder),
       _server = _names(WebDavDrive.address(server)).length,
       _client = client ?? http.Client();

  final Uri _base;

  /// How many of [_base]'s names are the account's server address.
  final int _server;
  final String user;
  final String password;
  final http.Client _client;

  static List<String> _names(Uri uri) => [
    ...uri.pathSegments.where((s) => s.isNotEmpty),
  ];

  static Uri _folderUri(String server, String folder) {
    final root = WebDavDrive.address(server);
    final segs = [
      ...root.pathSegments.where((s) => s.isNotEmpty),
      ...folder.split('/').where((s) => s.isNotEmpty),
    ];
    return root.replace(pathSegments: [...segs, '']);
  }

  Uri _uri(String path, {bool folder = false}) => _base.replace(
    pathSegments: [
      ..._base.pathSegments.where((s) => s.isNotEmpty),
      ...path.split('/').where((s) => s.isNotEmpty),
      if (folder) '',
    ],
  );

  Map<String, String> get _auth => user.isEmpty
      ? const {}
      : {
          'Authorization':
              'Basic ${base64.encode(utf8.encode('$user:$password'))}',
        };

  Future<http.StreamedResponse> _send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int>? body,
    File? file,
  }) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final http.BaseRequest r;
        if (file != null) {
          final s = http.StreamedRequest(method, uri)
            ..contentLength = file.lengthSync();
          unawaited(file.openRead().pipe(s.sink));
          r = s;
        } else {
          final q = http.Request(method, uri);
          if (body != null) q.bodyBytes = body;
          r = q;
        }
        r.headers.addAll({..._auth, ...headers});
        final resp = whileArriving(
          await sendWhileMoving(_client, r, const Duration(minutes: 5)),
          const Duration(minutes: 1),
        );
        if (resp.statusCode >= 500 && resp.statusCode != 507 && attempt < 2) {
          await resp.stream.drain<void>();
          await Future<void>.delayed(Duration(seconds: 1 << attempt));
          continue;
        }
        return offlineWhenLost(resp);
      } on SocketException {
        if (attempt >= 2) throw const DriveError(DriveProblem.unreachable);
      } on TimeoutException {
        if (attempt >= 2) throw const DriveError(DriveProblem.unreachable);
      } on http.ClientException {
        if (attempt >= 2) throw const DriveError(DriveProblem.unreachable);
      } on HandshakeException {
        throw const DriveError(DriveProblem.unreachable);
      }
      await Future<void>.delayed(Duration(seconds: 1 << attempt));
    }
  }

  Future<http.Response> _call(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int>? body,
  }) async => http.Response.fromStream(
    await _send(method, uri, headers: headers, body: body),
  );

  /// A 403 is about one file or folder (a rule, a firewall), not the
  /// sign-in.
  static Never _fail(int status) {
    if (status == 401) throw DriveError(DriveProblem.auth, status: status);
    if (status == 507) throw DriveError(DriveProblem.full, status: status);
    throw DriveError(DriveProblem.status, status: status);
  }

  @override
  Future<bool> prepare() async {
    final r = await _propfind(_base, depth: 0);
    if (r.statusCode < 300) return false;
    if (r.statusCode != 404) _fail(r.statusCode);
    // The server's address is there: a server may not answer for the folders
    // above it.
    final names = _names(_base);
    final there = min(_server, max(0, names.length - 1));
    await _makeFolders(names.sublist(0, there), names.sublist(there));
    return true;
  }

  /// Makes each folder along [segs], under [start].
  Future<void> _makeFolders(List<String> start, List<String> segs) async {
    for (var i = 1; i <= segs.length; i++) {
      final uri = _base.replace(pathSegments: [...start, ...segs.take(i), '']);
      final r = await _call('MKCOL', uri);
      // 405: already there.
      if (r.statusCode >= 300 && r.statusCode != 405) {
        if (r.statusCode == 401) _fail(r.statusCode);
        if (r.statusCode == 507) _fail(r.statusCode);
        throw DriveError(DriveProblem.cantMakeFolder, status: r.statusCode);
      }
    }
  }

  Future<void> _parents(String path) async {
    final segs = path.split('/').where((s) => s.isNotEmpty).toList();
    if (segs.length > 1) {
      await _makeFolders(_names(_base), segs.sublist(0, segs.length - 1));
    }
  }

  Future<http.Response> _propfind(Uri uri, {required int depth}) => _call(
    'PROPFIND',
    uri,
    headers: {'Depth': '$depth', 'Content-Type': 'application/xml'},
    body: _propBody,
  );

  static final _propBody =
      '<?xml version="1.0"?>'
              '<d:propfind xmlns:d="DAV:"><d:prop><d:resourcetype/>'
              '<d:getcontentlength/><d:getlastmodified/><d:getetag/>'
              '</d:prop></d:propfind>'
          .codeUnits;

  /// The entries of a PROPFIND answer, paths relative to the folder.
  List<DriveItem> _items(String xml) {
    final doc = XmlDocument.parse(xml);
    final basePath = Uri.decodeFull(_base.path);
    final out = <DriveItem>[];
    for (final resp in doc.findAllElements('response', namespaceUri: 'DAV:')) {
      final href = resp
          .findElements('href', namespaceUri: 'DAV:')
          .firstOrNull
          ?.innerText;
      if (href == null) continue;
      var path = Uri.decodeFull(Uri.parse(href).path);
      if (!path.startsWith(basePath)) continue;
      path = path.substring(basePath.length).replaceAll(RegExp(r'^/+|/+$'), '');
      String? prop(String name) => resp
          .findAllElements(name, namespaceUri: 'DAV:')
          .firstOrNull
          ?.innerText;
      final folder = resp
          .findAllElements('collection', namespaceUri: 'DAV:')
          .isNotEmpty;
      out.add(
        DriveItem(
          path: path,
          folder: folder,
          size: int.tryParse(prop('getcontentlength') ?? '') ?? 0,
          modified: _date(prop('getlastmodified')),
          rev: prop('getetag') ?? '',
        ),
      );
    }
    return out;
  }

  @override
  Future<List<DriveItem>> listAll() async {
    final out = <DriveItem>[];
    final queue = [''];
    while (queue.isNotEmpty) {
      final dir = queue.removeLast();
      final r = await _propfind(_uri(dir, folder: true), depth: 1);
      if (r.statusCode == 404) continue;
      if (r.statusCode >= 300) _fail(r.statusCode);
      for (final i in _items(r.body)) {
        if (i.path == dir) continue;
        if (i.folder) {
          queue.add(i.path);
        } else {
          out.add(i);
        }
      }
    }
    return out;
  }

  @override
  Future<DriveItem?> stat(String path) async {
    final r = await _propfind(_uri(path), depth: 0);
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) _fail(r.statusCode);
    return _items(r.body).firstOrNull;
  }

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) async {
    final r = await _call('GET', _uri(path));
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) _fail(r.statusCode);
    return (
      bytes: r.bodyBytes,
      rev: _strong(r.headers['etag']) ?? _contentRev(r.bodyBytes),
    );
  }

  static const _content = 'content:';

  static String _contentRev(Uint8List bytes) =>
      '$_content${sha1.convert(bytes)}';

  /// [etag] if a write can be conditional on it: `If-Match` never matches
  /// a weak one.
  static String? _strong(String? etag) =>
      etag == null || etag.isEmpty || etag.startsWith('W/') ? null : etag;

  @override
  Future<void> download(String path, File dest) async {
    final r = await _send('GET', _uri(path));
    if (r.statusCode >= 300) {
      await r.stream.drain<void>();
      _fail(r.statusCode);
    }
    await r.stream.pipe(dest.openWrite());
  }

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    await _parents(path);
    final byContent = ifRev != null && ifRev.startsWith(_content);
    if (byContent) {
      final now = await _call('GET', _uri(path));
      if (now.statusCode == 404) throw DriveConflict(path);
      if (now.statusCode >= 300) _fail(now.statusCode);
      if (_contentRev(now.bodyBytes) != ifRev) throw DriveConflict(path);
    }
    final r = await _call(
      'PUT',
      _uri(path),
      body: bytes,
      headers: {
        'Content-Type': 'application/octet-stream',
        if (ifRev != null && ifRev.isNotEmpty && !byContent) 'If-Match': ifRev,
        if (ifRev != null && ifRev.isEmpty) 'If-None-Match': '*',
      },
    );
    if (r.statusCode == 412) throw DriveConflict(path);
    if (r.statusCode >= 300) _fail(r.statusCode);
    return _strong(r.headers['etag']) ?? _contentRev(bytes);
  }

  @override
  Future<String> upload(String path, File source) async {
    await _parents(path);
    final r = await _send(
      'PUT',
      _uri(path),
      file: source,
      headers: {'Content-Type': 'application/octet-stream'},
    );
    await r.stream.drain<void>();
    if (r.statusCode >= 300) _fail(r.statusCode);
    return r.headers['etag'] ?? (await stat(path))?.rev ?? '';
  }

  @override
  Future<void> delete(String path) async {
    final r = await _call('DELETE', _uri(path));
    if (r.statusCode >= 300 && r.statusCode != 404) _fail(r.statusCode);
  }

  @override
  Future<void> move(String from, String to) async {
    await _parents(to);
    final r = await _call(
      'MOVE',
      _uri(from),
      headers: {'Destination': _uri(to).toString(), 'Overwrite': 'T'},
    );
    if (r.statusCode >= 300) _fail(r.statusCode);
  }
}

DateTime? _date(String? http) {
  if (http == null || http.isEmpty) return null;
  try {
    return HttpDate.parse(http);
  } on Object {
    return null;
  }
}
