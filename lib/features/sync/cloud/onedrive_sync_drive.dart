import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/net/moving_send.dart';
import '../../import/cloud/oauth/oauth.dart';
import '../../import/cloud/onedrive/graph_client.dart';
import 'sync_drive.dart';

/// A sync folder on OneDrive, through Microsoft Graph with path-based
/// addresses (`/me/drive/root:/<folder>/<path>:`). Revs are the items'
/// eTags; conditional writes send `If-Match` (or fail when a file
/// exists). Files over 4 MB go up in an upload session, a slice at a time.
class OneDriveSyncDrive extends SyncDrive {
  OneDriveSyncDrive({
    required this.tokens,
    required this.folder,
    this.client,
    Future<void> Function(Duration)? sleep,
  }) : _graph = GraphClient(tokens: tokens, client: client, sleep: sleep);

  final OAuthTokenStore tokens;

  /// The folder's path ("/Encore Sync").
  final String folder;
  final http.Client? client;
  final GraphClient _graph;

  /// Up to this size a file goes up in one request.
  static const simpleLimit = 4 * 1024 * 1024;

  /// An upload session's slice: a multiple of 320 KiB, as Graph asks.
  static const sliceSize = 16 * 320 * 1024;

  static const _select =
      'id,name,size,eTag,lastModifiedDateTime,file,folder,'
      'parentReference';

  List<String> _segs(String p) =>
      p.split('/').where((s) => s.isNotEmpty).toList();

  /// [path] under the sync folder, from the drive's root.
  String _full(String path) =>
      '/${[..._segs(folder), ..._segs(path)].join('/')}';

  Uri _item(String path, {String suffix = '', Map<String, String>? query}) =>
      GraphClient.item(_full(path), suffix: suffix, query: query);

  /// Sends through Graph, turning a lost connection or sign-in into a
  /// [DriveError].
  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on GraphOffline {
      throw const DriveError(DriveProblem.unreachable);
    } on OAuthFailed catch (e) {
      throw DriveError(DriveProblem.auth, detail: e.reason);
    }
  }

  Future<http.Response> _call(
    String method,
    Uri uri, {
    Object? json,
    List<int>? bytes,
    Map<String, String> headers = const {},
    bool auth = true,
  }) => _guard(
    () => _graph.call(
      () => GraphClient.request(
        method,
        uri,
        json: json,
        bytes: bytes,
        headers: headers,
      ),
      auth: auth,
    ),
  );

  static Never _fail(http.Response r) {
    final s = r.statusCode;
    if (s == 401) throw DriveError(DriveProblem.auth, status: s);
    final code = GraphClient.errorCode(r);
    if (s == 507 || code == 'quotaLimitReached') {
      throw DriveError(DriveProblem.full, status: s);
    }
    throw DriveError(DriveProblem.status, status: s, detail: code);
  }

  DriveItem _driveItem(Map<String, Object?> j, String path) => DriveItem(
    path: path,
    size: (j['size'] as num?)?.toInt() ?? 0,
    modified: DateTime.tryParse(j['lastModifiedDateTime'] as String? ?? ''),
    rev: j['eTag'] as String? ?? '',
    folder: j['folder'] != null,
  );

  /// The item at [full] (from the drive's root), or null if none.
  Future<Map<String, Object?>?> _meta(String full) async {
    final r = await _call('GET', GraphClient.item(full));
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) _fail(r);
    return GraphClient.decode(r);
  }

  @override
  bool get ignoresCase => true;

  @override
  Future<bool> prepare() async {
    final existing = await _meta(_full(''));
    if (existing != null) {
      if (existing['folder'] == null) {
        throw const DriveError(DriveProblem.cantMakeFolder);
      }
      return false;
    }
    return _makeFolders(_segs(folder));
  }

  /// Makes each folder along [segs] (from the drive's root). True when
  /// the last one was made.
  Future<bool> _makeFolders(List<String> segs) async {
    var made = false;
    for (var i = 0; i < segs.length; i++) {
      final parent = '/${segs.take(i).join('/')}';
      final r = await _call(
        'POST',
        GraphClient.item(parent, suffix: '/children'),
        json: {
          'name': segs[i],
          'folder': <String, Object?>{},
          '@microsoft.graph.conflictBehavior': 'fail',
        },
      );
      if (r.statusCode == 409) {
        made = false;
        continue;
      }
      if (r.statusCode >= 300) {
        if (r.statusCode == 401) _fail(r);
        if (r.statusCode == 507) _fail(r);
        throw DriveError(DriveProblem.cantMakeFolder, status: r.statusCode);
      }
      made = true;
    }
    return made;
  }

  /// Makes the folders [path] sits in (under the sync folder).
  Future<void> _parents(String path) async {
    final segs = [..._segs(folder), ..._segs(path)];
    if (segs.length > 1) await _makeFolders(segs.sublist(0, segs.length - 1));
  }

  @override
  Future<List<DriveItem>> listAll() async {
    final out = <DriveItem>[];
    final queue = [''];
    while (queue.isNotEmpty) {
      final dir = queue.removeLast();
      final (items, failed) = await _guard(
        () => _graph.collect(
          _item(
            dir,
            suffix: '/children',
            query: {r'$select': _select, r'$top': '200'},
          ),
        ),
      );
      if (items == null) {
        if (failed!.statusCode == 404) continue;
        _fail(failed);
      }
      for (final j in items) {
        final name = j['name'] as String? ?? '';
        if (name.isEmpty) continue;
        final path = dir.isEmpty ? name : '$dir/$name';
        if (j['folder'] != null) {
          queue.add(path);
        } else if (j['file'] != null) {
          out.add(_driveItem(j, path));
        }
      }
    }
    return out;
  }

  @override
  Future<DriveItem?> stat(String path) async {
    final j = await _meta(_full(path));
    return j == null ? null : _driveItem(j, path);
  }

  /// The file's metadata and a download link, or null if there's none.
  Future<(Map<String, Object?>, Uri)?> _link(String path) async {
    final j = await _meta(_full(path));
    if (j == null) return null;
    final url = j['@microsoft.graph.downloadUrl'] as String?;
    if (url == null) {
      throw const DriveError(DriveProblem.status, detail: 'not a file');
    }
    return (j, Uri.parse(url));
  }

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) async {
    final link = await _link(path);
    if (link == null) return null;
    final (j, url) = link;
    // The link carries its own authorization.
    final r = await _call('GET', url, auth: false);
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) _fail(r);
    return (bytes: r.bodyBytes, rev: j['eTag'] as String? ?? '');
  }

  @override
  Future<void> download(String path, File dest) async {
    final link = await _link(path);
    if (link == null) throw const DriveError(DriveProblem.status, status: 404);
    final r = await _guard(
      () => _graph.send(() => http.Request('GET', link.$2), auth: false),
    );
    if (r.statusCode >= 300) {
      _fail(await http.Response.fromStream(r));
    }
    try {
      await whileArriving(
        r,
        const Duration(minutes: 1),
      ).stream.pipe(dest.openWrite());
    } on http.ClientException {
      throw const DriveError(DriveProblem.unreachable);
    } on SocketException {
      throw const DriveError(DriveProblem.unreachable);
    }
  }

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    if (bytes.length > simpleLimit) {
      return _session(
        path,
        bytes.length,
        (start, end) async => bytes.sublist(start, end),
        ifRev: ifRev,
      );
    }
    return _put(path, bytes, ifRev: ifRev);
  }

  @override
  Future<String> upload(String path, File source) async {
    final length = await source.length();
    if (length > simpleLimit) {
      final raf = await source.open();
      try {
        return await _session(path, length, (start, end) async {
          await raf.setPosition(start);
          return raf.read(end - start);
        });
      } finally {
        await raf.close();
      }
    }
    return _put(path, await source.readAsBytes());
  }

  /// [ifRev] as Graph's conflict behaviour and `If-Match`.
  static (String, Map<String, String>) _conditions(String? ifRev) => (
    ifRev != null && ifRev.isEmpty ? 'fail' : 'replace',
    {if (ifRev != null && ifRev.isNotEmpty) 'If-Match': ifRev},
  );

  /// Thrown when Graph turns down a conditional write.
  static bool _conflict(http.Response r, String? ifRev) =>
      ifRev != null &&
      (r.statusCode == 412 ||
          r.statusCode == 409 ||
          (ifRev.isNotEmpty && r.statusCode == 404));

  /// One-request upload (up to 4 MB). Makes the parent folders when Graph
  /// says they aren't there.
  Future<String> _put(String path, List<int> bytes, {String? ifRev}) async {
    final (behavior, headers) = _conditions(ifRev);
    final uri = _item(
      path,
      suffix: '/content',
      query: {'@microsoft.graph.conflictBehavior': behavior},
    );
    Future<http.Response> put() => _call(
      'PUT',
      uri,
      bytes: bytes,
      headers: {'Content-Type': 'application/octet-stream', ...headers},
    );
    var r = await put();
    if (r.statusCode == 404 && (ifRev == null || ifRev.isEmpty)) {
      await _parents(path);
      r = await put();
    }
    if (_conflict(r, ifRev)) throw DriveConflict(path);
    if (r.statusCode >= 300) _fail(r);
    return GraphClient.decode(r)['eTag'] as String? ?? '';
  }

  /// Uploads [length] bytes in an upload session, reading each slice with
  /// [slice] so the whole file is never in memory.
  Future<String> _session(
    String path,
    int length,
    Future<List<int>> Function(int start, int end) slice, {
    String? ifRev,
  }) async {
    final (behavior, headers) = _conditions(ifRev);
    Future<http.Response> open() => _call(
      'POST',
      _item(path, suffix: '/createUploadSession'),
      json: {
        'item': {'@microsoft.graph.conflictBehavior': behavior},
      },
      headers: headers,
    );
    var r = await open();
    if (r.statusCode == 404 && (ifRev == null || ifRev.isEmpty)) {
      await _parents(path);
      r = await open();
    }
    if (_conflict(r, ifRev)) throw DriveConflict(path);
    if (r.statusCode >= 300) _fail(r);
    final url = GraphClient.decode(r)['uploadUrl'] as String?;
    if (url == null) {
      throw DriveError(DriveProblem.status, status: r.statusCode);
    }
    final upload = Uri.parse(url);
    try {
      for (var start = 0; start < length; start += sliceSize) {
        final end = (start + sliceSize).clamp(0, length);
        final bytes = await slice(start, end);
        r = await _call(
          'PUT',
          upload,
          bytes: bytes,
          auth: false,
          headers: {'Content-Range': 'bytes $start-${end - 1}/$length'},
        );
        if (end < length) {
          if (r.statusCode != 202) _failSlice(r, path, ifRev);
          continue;
        }
        if (r.statusCode >= 300) _failSlice(r, path, ifRev);
      }
    } on Object {
      unawaited(_cancel(upload));
      rethrow;
    }
    return GraphClient.decode(r)['eTag'] as String? ?? '';
  }

  Never _failSlice(http.Response r, String path, String? ifRev) {
    if (_conflict(r, ifRev)) throw DriveConflict(path);
    _fail(r);
  }

  Future<void> _cancel(Uri upload) async {
    try {
      await _call('DELETE', upload, auth: false);
    } on Object {
      // The session expires on its own.
    }
  }

  @override
  Future<void> delete(String path) async {
    final r = await _call('DELETE', _item(path));
    if (r.statusCode >= 300 && r.statusCode != 404) _fail(r);
  }

  @override
  Future<void> move(String from, String to) async {
    final fromSegs = _segs(from);
    final toSegs = _segs(to);
    final sameParent =
        fromSegs.length == toSegs.length &&
        fromSegs.take(fromSegs.length - 1).join('/') ==
            toSegs.take(toSegs.length - 1).join('/');
    final body = <String, Object?>{'name': toSegs.last};
    if (!sameParent) {
      await _parents(to);
      final parent = await _meta(
        _full(toSegs.take(toSegs.length - 1).join('/')),
      );
      final id = parent?['id'] as String?;
      if (id == null) throw const DriveError(DriveProblem.cantMakeFolder);
      body['parentReference'] = {'id': id};
    }
    Future<http.Response> patch() => _call(
      'PATCH',
      _item(from, query: {'@microsoft.graph.conflictBehavior': 'replace'}),
      json: body,
    );
    var r = await patch();
    if (r.statusCode == 409) {
      // Something is already at [to]: replace it.
      await delete(to);
      r = await patch();
    }
    if (r.statusCode >= 300) _fail(r);
  }
}
