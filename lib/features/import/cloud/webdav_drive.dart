import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../../../core/net/moving_send.dart';
import 'cloud_drive.dart';

/// A WebDAV server (Nextcloud, ownCloud, a NAS…) browsed for import: a
/// folder is listed with `PROPFIND` (depth 1), a file read with `GET`.
/// Nothing on the server is changed.
class WebDavDrive implements CloudDrive {
  WebDavDrive({
    required String server,
    this.user = '',
    this.password = '',
    this._client,
  }) : _server = server.trim();

  final String _server;
  final String user;
  final String password;
  final http.Client? _client;

  static const _timeout = Duration(seconds: 60);

  /// The server's address as typed, with `https://` added when it has no
  /// scheme. Throws a [CloudError] when it isn't a web address.
  static Uri address(String server) {
    final s = server.trim();
    if (s.isEmpty) throw const CloudError(CloudProblem.noServer);
    final withScheme = s.contains('://') ? s : 'https://$s';
    final uri = Uri.tryParse(withScheme);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw const CloudError(CloudProblem.badAddress);
    }
    // A folder: listing it resolves names under it, not beside it.
    return uri.path.endsWith('/') ? uri : uri.replace(path: '${uri.path}/');
  }

  Map<String, String> get _auth => user.isEmpty
      ? const {}
      : {
          'Authorization':
              'Basic ${base64.encode(utf8.encode('$user:$password'))}',
        };

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    String? body,
  }) async {
    final r = http.Request(method, uri)..headers.addAll({..._auth, ...headers});
    if (body != null) r.body = body;
    final client = _client ?? http.Client();
    try {
      final streamed = await sendWhileMoving(client, r, _timeout);
      return await readWhileMoving(streamed, _timeout);
    } on SocketException {
      throw const CloudError(CloudProblem.unreachable);
    } on HandshakeException {
      throw const CloudError(CloudProblem.unreachable);
    } on TimeoutException {
      throw const CloudError(CloudProblem.unreachable);
    } on http.ClientException {
      throw const CloudError(CloudProblem.unreachable);
    } finally {
      if (_client == null) client.close();
    }
  }

  static void _throwFor(http.Response r) {
    if (r.statusCode == 401) throw const CloudError(CloudProblem.badLogin);
    throw CloudError(CloudProblem.status, status: r.statusCode);
  }

  static const _propfind =
      '<?xml version="1.0" encoding="utf-8"?>'
      '<d:propfind xmlns:d="DAV:"><d:prop>'
      '<d:resourcetype/><d:getcontentlength/><d:getlastmodified/>'
      '</d:prop></d:propfind>';

  Future<List<CloudEntry>> _propfindAt(Uri folder, String depth) async {
    final r = await _send(
      'PROPFIND',
      folder,
      headers: {'Depth': depth, 'Content-Type': 'application/xml'},
      body: _propfind,
    );
    if (r.statusCode != 207) {
      // A plain web page answers 200 (or 405): not a WebDAV folder.
      if (r.statusCode < 300 || r.statusCode == 405) {
        throw const CloudError(CloudProblem.notFolder);
      }
      _throwFor(r);
    }
    try {
      return parseMultistatus(utf8.decode(r.bodyBytes), folder);
    } on XmlException {
      throw const CloudError(CloudProblem.notFolder);
    }
  }

  @override
  Future<void> check() => _propfindAt(address(_server), '0');

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) async {
    final uri = folder == null ? address(_server) : Uri.parse(folder.id);
    final entries = await _propfindAt(uri, '1');
    final shown = [
      for (final e in entries)
        if (e.folder || e.importable) e,
    ];
    final self = _trimSlash(uri.path);
    shown.removeWhere((e) => _trimSlash(Uri.parse(e.id).path) == self);
    shown.sort((a, b) {
      if (a.folder != b.folder) return a.folder ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return shown;
  }

  @override
  Future<CloudEntry?> latest(CloudEntry file) async {
    try {
      return (await _propfindAt(Uri.parse(file.id), '0')).firstOrNull;
    } on CloudError catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<Uint8List> download(CloudEntry file) async {
    final r = await _send('GET', Uri.parse(file.id));
    if (r.statusCode >= 300) _throwFor(r);
    return r.bodyBytes;
  }

  static String _trimSlash(String p) => p.replaceAll(RegExp(r'/+$'), '');

  /// Every entry in a `207 Multi-Status` [body], its address resolved
  /// against [base]. Folders' addresses end in `/`.
  static List<CloudEntry> parseMultistatus(String body, Uri base) {
    final doc = XmlDocument.parse(body);
    XmlElement? first(XmlElement e, String name) {
      for (final d in e.descendantElements) {
        if (d.localName == name) return d;
      }
      return null;
    }

    final entries = <CloudEntry>[];
    for (final r in doc.descendantElements) {
      if (r.localName != 'response') continue;
      final href = first(r, 'href')?.innerText.trim() ?? '';
      if (href.isEmpty) continue;
      final kind = first(r, 'resourcetype');
      final folder =
          kind != null &&
          kind.descendantElements.any((e) => e.localName == 'collection');
      var uri = base.resolve(href);
      if (folder && !uri.path.endsWith('/')) {
        uri = uri.replace(path: '${uri.path}/');
      }
      final segments = uri.pathSegments.where((s) => s.isNotEmpty);
      final length = first(r, 'getcontentlength')?.innerText.trim();
      final modified = first(r, 'getlastmodified')?.innerText.trim();
      entries.add(
        CloudEntry(
          id: uri.toString(),
          name: segments.isEmpty ? uri.host : segments.last,
          folder: folder,
          size: length == null ? null : int.tryParse(length),
          modified: modified == null ? null : _httpDate(modified),
        ),
      );
    }
    return entries;
  }

  static DateTime? _httpDate(String s) {
    try {
      return HttpDate.parse(s);
    } on Object {
      return null;
    }
  }
}
