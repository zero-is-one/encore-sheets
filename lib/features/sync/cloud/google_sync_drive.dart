import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../import/cloud/oauth/oauth.dart';
import 'google_drive_api.dart';
import 'sync_drive.dart';

/// A sync folder on Google Drive (API v3). Drive addresses everything by
/// id, so paths are resolved folder by folder (folder ids are cached).
/// The app only has `drive.file` access: it sees the files it wrote.
///
/// A file's rev is its `headRevisionId`, which changes with its content.
/// Drive has no conditional write: the rev is re-read right before a
/// write, and a new file is checked for a twin made at the same time.
class GoogleSyncDrive extends SyncDrive {
  GoogleSyncDrive({
    required this.tokens,
    required this.folder,
    this.folderId = '',
    this.client,
    @visibleForTesting Duration retryDelay = const Duration(seconds: 1),
    @visibleForTesting int chunkSize = 8 << 20,
    @visibleForTesting this.smallFile = 5 << 20,
  }) : _api = GoogleDriveApi(
         tokens: tokens,
         client: client,
         retryDelay: retryDelay,
         chunkSize: chunkSize,
       );

  final OAuthTokenStore tokens;

  /// The folder's path ("/Encore Sync"), under My Drive.
  final String folder;

  /// The folder's id (Drive addresses folders by id). Used over [folder]
  /// when given.
  final String folderId;
  final http.Client? client;

  /// Files up to this size are uploaded in one request.
  final int smallFile;

  final GoogleDriveApi _api;

  // drive.file: only files the app wrote.
  @override
  bool get seesAllFiles => false;

  static const _base = GoogleDriveApi.api;

  /// Folder ids by path relative to the sync folder ('' : the folder).
  final _ids = <String, String>{};

  /// The id of the sync folder in use (after [prepare], or once resolved).
  String get resolvedFolderId => _ids[''] ?? folderId;

  static List<String> _segs(String path) =>
      path.split('/').where((s) => s.isNotEmpty).toList();

  static String _rev(Map<String, Object?> j) => GoogleDriveApi.rev(j);

  Future<String> _makeFolder(String parent, String name) async {
    try {
      final j = await _api.json(
        'POST',
        GoogleDriveApi.uri('$_base/files', {'fields': 'id'}),
        body: {
          'name': name,
          'mimeType': GoogleDriveApi.folderMime,
          'parents': [parent],
        },
      );
      return j!['id']! as String;
    } on DriveError catch (e) {
      if (e.problem == DriveProblem.auth || e.problem == DriveProblem.full) {
        rethrow;
      }
      throw DriveError(
        DriveProblem.cantMakeFolder,
        status: e.status,
        detail: e.detail,
      );
    }
  }

  /// Walks [segs] down from folder [start]; null when one is missing and
  /// not [create]d.
  Future<String?> _walk(
    String start,
    List<String> segs, {
    required bool create,
  }) async {
    var id = start;
    for (final s in segs) {
      final found =
          (await _api.children(id, name: s, folders: true)).firstOrNull?['id']
              as String?;
      if (found == null && !create) return null;
      id = found ?? await _makeFolder(id, s);
    }
    return id;
  }

  Future<String> _rootId() async {
    final cached = _ids[''];
    if (cached != null) return cached;
    if (folderId.isNotEmpty) return _ids[''] = folderId;
    final id = await _walk('root', _segs(folder), create: false);
    if (id == null) throw const DriveError(DriveProblem.missingFolder);
    return _ids[''] = id;
  }

  /// The id of the folder at [segs] under the sync folder; null when it
  /// isn't there and not [create]d.
  Future<String?> _dir(List<String> segs, {bool create = false}) async {
    var id = await _rootId();
    for (var i = 0; i < segs.length; i++) {
      final key = segs.take(i + 1).join('/');
      final cached = _ids[key];
      if (cached != null) {
        id = cached;
        continue;
      }
      final next = await _walk(id, [segs[i]], create: create);
      if (next == null) return null;
      id = _ids[key] = next;
    }
    return id;
  }

  /// The file at [path], and its folder's id.
  Future<({Map<String, Object?> j, String parent})?> _find(String path) async {
    final segs = _segs(path);
    if (segs.isEmpty) return null;
    final parent = await _dir(segs.sublist(0, segs.length - 1));
    if (parent == null) return null;
    final f = (await _api.children(
      parent,
      name: segs.last,
      folders: false,
    )).firstOrNull;
    return f == null ? null : (j: f, parent: parent);
  }

  /// The folder id (made if needed) and the file already there for [path].
  Future<({String parent, String name, Map<String, Object?>? old})> _target(
    String path,
  ) async {
    final segs = _segs(path);
    final parent = (await _dir(
      segs.sublist(0, segs.length - 1),
      create: true,
    ))!;
    final old = (await _api.children(
      parent,
      name: segs.last,
      folders: false,
    )).firstOrNull;
    return (parent: parent, name: segs.last, old: old);
  }

  static DriveItem _item(String path, Map<String, Object?> j) => DriveItem(
    path: path,
    folder: GoogleDriveApi.isFolder(j),
    size: int.tryParse('${j['size'] ?? ''}') ?? 0,
    modified: DateTime.tryParse('${j['modifiedTime'] ?? ''}'),
    rev: _rev(j),
    id: j['id'] as String? ?? '',
  );

  @override
  Future<bool> prepare() async {
    _ids.clear();
    final segs = _segs(folder);
    if (folderId.isNotEmpty) {
      final j = await _api.json(
        'GET',
        GoogleDriveApi.uri('$_base/files/$folderId', {'fields': 'id,trashed'}),
        allow404: true,
      );
      if (j != null && j['trashed'] != true) {
        _ids[''] = folderId;
        return false;
      }
      if (segs.isEmpty) throw const DriveError(DriveProblem.missingFolder);
    }
    final found = await _walk('root', segs, create: false);
    if (found != null) {
      _ids[''] = found;
      return false;
    }
    _ids[''] = (await _walk('root', segs, create: true))!;
    return true;
  }

  @override
  Future<List<DriveItem>> listAll() async {
    final out = <DriveItem>[];
    final queue = [('', await _rootId())];
    while (queue.isNotEmpty) {
      final (dir, id) = queue.removeLast();
      final seen = <String>{};
      for (final j in await _api.children(id)) {
        final name = j['name'] as String? ?? '';
        // Drive allows twins: the oldest one counts.
        if (name.isEmpty || !seen.add(name)) continue;
        final path = dir.isEmpty ? name : '$dir/$name';
        if (GoogleDriveApi.isFolder(j)) {
          final fid = j['id']! as String;
          _ids[path] = fid;
          queue.add((path, fid));
        } else {
          out.add(_item(path, j));
        }
      }
    }
    return out;
  }

  @override
  Future<DriveItem?> stat(String path) async {
    final f = await _find(path);
    return f == null ? null : _item(path, f.j);
  }

  Future<http.StreamedResponse?> _media(String id) async {
    final r = await _api.send(
      'GET',
      GoogleDriveApi.uri('$_base/files/$id', {'alt': 'media'}),
    );
    if (r.statusCode == 404) {
      await r.stream.drain<void>();
      return null;
    }
    if (r.statusCode >= 300) await GoogleDriveApi.fail(r);
    return r;
  }

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) async {
    final f = await _find(path);
    if (f == null) return null;
    final r = await _media(f.j['id']! as String);
    if (r == null) return null;
    return (bytes: await r.stream.toBytes(), rev: _rev(f.j));
  }

  @override
  Future<void> download(String path, File dest) async {
    final f = await _find(path);
    final r = f == null ? null : await _media(f.j['id']! as String);
    if (r == null) throw const DriveError(DriveProblem.status, status: 404);
    await r.stream.pipe(dest.openWrite());
  }

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    final t = await _target(path);
    if (ifRev != null &&
        (ifRev.isEmpty
            ? t.old != null
            : t.old == null || _rev(t.old!) != ifRev)) {
      throw DriveConflict(path);
    }
    final Map<String, Object?> j;
    try {
      j = await _api.multipart(
        t.old?['id'] as String?,
        t.parent,
        t.name,
        bytes,
      );
    } on DriveError catch (e) {
      if (ifRev != null && e.status == 404) throw DriveConflict(path);
      rethrow;
    }
    if (ifRev != null && ifRev.isEmpty) await _checkTwin(t.parent, path, j);
    return _rev(j);
  }

  /// After making [path] only-if-new: when another device made the same
  /// file at the same time, the older one stays and ours goes.
  Future<void> _checkTwin(
    String parent,
    String path,
    Map<String, Object?> mine,
  ) async {
    final all = await _api.children(
      parent,
      name: _segs(path).last,
      folders: false,
    );
    if (all.length < 2 || all.first['id'] == mine['id']) return;
    await _deleteId(mine['id']! as String);
    throw DriveConflict(path);
  }

  @override
  Future<String> upload(String path, File source) async {
    final t = await _target(path);
    final id = t.old?['id'] as String?;
    final j = await source.length() <= smallFile
        ? await _api.multipart(id, t.parent, t.name, await source.readAsBytes())
        : await _api.resumable(id, t.parent, t.name, source);
    return _rev(j);
  }

  Future<void> _deleteId(String id) async {
    await _api.json(
      'DELETE',
      GoogleDriveApi.uri('$_base/files/$id'),
      allow404: true,
    );
  }

  @override
  Future<void> delete(String path) async {
    final f = await _find(path);
    if (f != null) await _deleteId(f.j['id']! as String);
  }

  @override
  Future<void> deleteItem(DriveItem item) async {
    final now = await _api.json(
      'GET',
      GoogleDriveApi.uri('$_base/files/${item.id}', {
        'fields': '${GoogleDriveApi.fields},parents,trashed',
      }),
      allow404: true,
    );
    if (now == null || now['trashed'] == true) return;
    final segs = _segs(item.path);
    final parent = await _dir(segs.sublist(0, segs.length - 1));
    if (_rev(now) != item.rev ||
        now['name'] != segs.last ||
        !((now['parents'] as List?)?.contains(parent) ?? true)) {
      throw DriveConflict(item.path);
    }
    await _deleteId(item.id);
  }

  @override
  Future<void> deleteAll(String path) async {
    final f = await _find(path);
    if (f == null) return;
    final all = await _api.children(
      f.parent,
      name: _segs(path).last,
      folders: false,
    );
    // The one that counts last, so that one stays if this fails.
    for (final j in all.reversed) {
      await _deleteId(j['id']! as String);
    }
  }

  @override
  Future<void> move(String from, String to) async {
    final f = await _find(from);
    if (f == null) throw const DriveError(DriveProblem.status, status: 404);
    final id = f.j['id']! as String;
    final segs = _segs(to);
    final parent = (await _dir(
      segs.sublist(0, segs.length - 1),
      create: true,
    ))!;
    final there = await _api.children(parent, name: segs.last, folders: false);
    if (there.any((old) => old['id'] != id)) throw DriveConflict(to);
    await _api.json(
      'PATCH',
      GoogleDriveApi.uri('$_base/files/$id', {
        'fields': 'id',
        if (parent != f.parent) ...{
          'addParents': parent,
          'removeParents': f.parent,
        },
      }),
      body: {'name': segs.last},
    );
  }
}
