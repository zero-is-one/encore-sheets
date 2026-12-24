import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/net/moving_send.dart';
import '../../import/cloud/dropbox/dropbox_api.dart';
import '../../import/cloud/oauth/oauth.dart';
import 'sync_drive.dart';

/// A sync folder on Dropbox. Conditional writes use upload modes: `update`
/// with the known rev, `add` for a file that mustn't exist yet.
class DropboxSyncDrive extends SyncDrive {
  DropboxSyncDrive({
    required this.tokens,
    required String folder,
    this.client,
    DropboxApi? api,
    this.singleUploadLimit = 150 << 20,
    this.chunkSize = 8 << 20,
  }) : folder = _normalize(folder),
       _api = api ?? DropboxApi.of(tokens, client: client);

  final OAuthTokenStore tokens;

  /// The folder's path ("/Encore Sync"; '' : the account's top).
  final String folder;
  final http.Client? client;
  final DropboxApi _api;

  /// Files larger than this go up in an upload session (Dropbox takes at
  /// most 150 MB in one request).
  final int singleUploadLimit;

  /// Each upload session request's share of a large file (a multiple of
  /// 4 MB).
  final int chunkSize;

  static String _normalize(String folder) {
    final segs = folder.split('/').where((s) => s.isNotEmpty);
    return segs.isEmpty ? '' : '/${segs.join('/')}';
  }

  String _path(String rel) {
    final segs = rel.split('/').where((s) => s.isNotEmpty);
    return '$folder/${segs.join('/')}';
  }

  /// Runs [call], turning Dropbox's failures into [DriveError]s.
  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DropboxFailure catch (e) {
      throw _error(e);
    }
  }

  static DriveError _error(DropboxFailure e) {
    if (e.auth || e.status == 403) {
      return DriveError(DriveProblem.auth, status: e.status);
    }
    if (e.unreachable) return const DriveError(DriveProblem.unreachable);
    if (e.full) {
      return DriveError(DriveProblem.full, status: e.status, detail: e.summary);
    }
    return DriveError(DriveProblem.status, status: e.status, detail: e.summary);
  }

  @override
  bool get ignoresCase => true;

  @override
  Future<bool> prepare() => _guard(() async {
    if (folder.isEmpty) return false;
    try {
      await _api.rpc('files/create_folder_v2', {
        'path': folder,
        'autorename': false,
      });
      return true;
    } on DropboxFailure catch (e) {
      if (e.summary.contains('conflict/folder')) return false;
      if (e.status == 409 && !e.full) {
        throw DriveError(
          DriveProblem.cantMakeFolder,
          status: 409,
          detail: e.summary,
        );
      }
      rethrow;
    }
  });

  @override
  Future<List<DriveItem>> listAll() => _guard(() async {
    final folders = <String, String>{};
    final files = <Map<String, Object?>>[];
    Map<String, Object?> page;
    try {
      page = await _api.rpc('files/list_folder', {
        'path': folder,
        'recursive': true,
        'include_deleted': false,
        'limit': 2000,
      });
    } on DropboxFailure catch (e) {
      if (e.notFound) throw const DriveError(DriveProblem.missingFolder);
      rethrow;
    }
    while (true) {
      for (final raw in (page['entries'] as List?) ?? const []) {
        if (raw is! Map) continue;
        final e = raw.cast<String, Object?>();
        final lower = e['path_lower'] as String? ?? '';
        switch (e['.tag']) {
          case 'folder':
            folders[lower] = e['name'] as String? ?? lower.split('/').last;
          case 'file':
            files.add(e);
        }
      }
      if (page['has_more'] != true) break;
      page = await _api.rpc('files/list_folder/continue', {
        'cursor': page['cursor'],
      });
    }
    final base = folder.toLowerCase();
    // Dropbox only promises the right case for a path's last name, so
    // each folder's name comes from its own entry.
    String display(String lower) {
      if (lower == base || lower.length <= base.length) return '';
      final cut = lower.lastIndexOf('/');
      final parent = display(lower.substring(0, cut));
      final name = folders[lower] ?? lower.substring(cut + 1);
      return parent.isEmpty ? name : '$parent/$name';
    }

    return [
      for (final f in files)
        _item(f, () {
          final lower = f['path_lower'] as String? ?? '';
          final parent = display(lower.substring(0, lower.lastIndexOf('/')));
          final name = f['name'] as String? ?? '';
          return parent.isEmpty ? name : '$parent/$name';
        }()),
    ];
  });

  static DriveItem _item(Map<String, Object?> m, String path) => DriveItem(
    path: path,
    folder: m['.tag'] == 'folder',
    size: (m['size'] as num?)?.toInt() ?? 0,
    modified: DateTime.tryParse(m['server_modified'] as String? ?? ''),
    rev: m['rev'] as String? ?? '',
  );

  @override
  Future<DriveItem?> stat(String path) => _guard(() async {
    try {
      final m = await _api.rpc('files/get_metadata', {'path': _path(path)});
      return _item(m, path);
    } on DropboxFailure catch (e) {
      if (e.notFound) return null;
      rethrow;
    }
  });

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) =>
      _guard(() async {
        final http.StreamedResponse r;
        try {
          r = await _api.content('files/download', {'path': _path(path)});
        } on DropboxFailure catch (e) {
          if (e.notFound) return null;
          rethrow;
        }
        final bytes = await _api.read(r);
        return (
          bytes: bytes,
          rev: DropboxApi.resultOf(r)['rev'] as String? ?? '',
        );
      });

  @override
  Future<void> download(String path, File dest) => _guard(() async {
    final r = await _api.content('files/download', {'path': _path(path)});
    await offlineWhenLost(whileArriving(r, _api.quiet)).stream
        .pipe(dest.openWrite());
  });

  Map<String, Object?> _commit(String path, {String? ifRev}) => {
    'path': _path(path),
    'mode': switch (ifRev) {
      null => 'overwrite',
      '' => 'add',
      final rev => {'.tag': 'update', 'update': rev},
    },
    'autorename': false,
    'mute': true,
    'strict_conflict': ifRev != null,
  };

  /// The rev in an upload's answer (the new file's metadata).
  Future<String> _rev(http.StreamedResponse r) async =>
      _field(utf8.decode(await _api.read(r)), 'rev');

  static String _field(String json, String key) {
    try {
      final j = jsonDecode(json);
      if (j is Map) return j[key] as String? ?? '';
    } on FormatException {
      // Not JSON.
    }
    return '';
  }

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) =>
      _guard(() async {
        try {
          final r = await _api.content(
            'files/upload',
            _commit(path, ifRev: ifRev),
            body: DropboxBody.bytes(bytes),
          );
          return await _rev(r);
        } on DropboxFailure catch (e) {
          if (ifRev != null && e.conflict) throw DriveConflict(path);
          // An update whose file was deleted meanwhile.
          if (ifRev != null && ifRev.isNotEmpty && e.notFound) {
            throw DriveConflict(path);
          }
          rethrow;
        }
      });

  @override
  Future<String> upload(String path, File source) => _guard(() async {
    final size = await source.length();
    if (size <= singleUploadLimit) {
      final r = await _api.content(
        'files/upload',
        _commit(path),
        body: DropboxBody.file(source, 0, size),
      );
      return _rev(r);
    }
    final start = await _api.content('files/upload_session/start', {
      'close': false,
    }, body: DropboxBody.file(source, 0, chunkSize));
    final id = _sessionId(utf8.decode(await _api.read(start)));
    var offset = chunkSize;
    while (size - offset > chunkSize) {
      final r = await _api.content('files/upload_session/append_v2', {
        'cursor': {'session_id': id, 'offset': offset},
        'close': false,
      }, body: DropboxBody.file(source, offset, offset + chunkSize));
      await _api.read(r);
      offset += chunkSize;
    }
    final r = await _api.content('files/upload_session/finish', {
      'cursor': {'session_id': id, 'offset': offset},
      'commit': _commit(path),
    }, body: DropboxBody.file(source, offset, size));
    return _rev(r);
  });

  static String _sessionId(String body) {
    final id = _field(body, 'session_id');
    if (id.isEmpty) {
      throw const DriveError(DriveProblem.status, detail: 'no session id');
    }
    return id;
  }

  @override
  Future<void> delete(String path) => _guard(() async {
    try {
      await _api.rpc('files/delete_v2', {'path': _path(path)});
    } on DropboxFailure catch (e) {
      if (!e.notFound) rethrow;
    }
  });

  @override
  Future<void> move(String from, String to) => _guard(() async {
    // Dropbox ignores case: the same file, there already. (It can't rename
    // just the case, and a "conflict" with itself would delete it.)
    if (from.toLowerCase() == to.toLowerCase()) return;
    final args = {
      'from_path': _path(from),
      'to_path': _path(to),
      'autorename': false,
    };
    try {
      await _api.rpc('files/move_v2', args);
    } on DropboxFailure catch (e) {
      if (!e.summary.startsWith('to/conflict')) rethrow;
      await delete(to);
      await _api.rpc('files/move_v2', args);
    }
  });
}
