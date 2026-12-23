import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import '../../../core/storage/disk_space.dart';
import '../../sync/cloud/sync_drive.dart';
import 'backup_folder.dart';

/// A folder on this device, a USB drive or a network share, used like a
/// cloud folder. Each file is written beside its place and then renamed,
/// so one that's there is whole.
class FolderDrive extends SyncDrive {
  FolderDrive(this.root, {this.inside});

  final Directory root;

  /// Must be there already, or the drive isn't connected ([root] itself is
  /// made when it's missing); null when [root] can always be made.
  final Directory? inside;

  /// Left free on the drive, so backups never fill it.
  @visibleForTesting
  static int spare = 200 * 1024 * 1024;

  static const _partial = '.partial';

  /// The file at [path] of the folder on the disk.
  File file(String path) => File('${root.path}/$path');

  bool get _connected => inside?.existsSync() ?? true;

  /// Runs [f], its file errors told as a drive's.
  Future<T> _do<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on FileSystemException catch (e) {
      if (isStorageFull(e)) {
        throw DriveError(DriveProblem.full, detail: '$e');
      }
      throw DriveError(
        _connected ? DriveProblem.status : DriveProblem.unreachable,
        detail: '$e',
      );
    }
  }

  /// Throws when [bytes] more wouldn't leave [spare] free.
  Future<void> needRoom(int bytes) async {
    final free = await DiskSpace.freeAt(root.path);
    if (free != null && free < bytes + spare) {
      throw DriveError(DriveProblem.full, detail: '$bytes needed, $free free');
    }
  }

  @override
  Future<bool> prepare() => _do(() async {
    if (!_connected) throw const DriveError(DriveProblem.unreachable);
    if (root.existsSync()) return false;
    await root.create(recursive: true);
    return true;
  });

  @override
  Future<List<DriveItem>> listAll() => _do(() {
    final path = root.path;
    return Isolate.run(() => _list(path));
  });

  /// The files in the folders backups are in: others may hold anything.
  static List<DriveItem> _list(String root) => [
    for (final name in BackupFolder.folders) ..._listIn(root, name),
  ];

  static List<DriveItem> _listIn(String root, String name) {
    final dir = Directory('$root/$name');
    if (!dir.existsSync()) return const [];
    final before = DateTime.now().subtract(const Duration(days: 1));
    final out = <DriveItem>[];
    for (final e in dir.listSync(recursive: true)) {
      if (e is! File) continue;
      final stat = e.statSync();
      final path =
          '$name/'
          '${e.path.substring(dir.path.length + 1).replaceAll(r'\', '/')}';
      if (path.endsWith(_partial)) {
        // Left when the app was closed, or another device's in the making.
        final whole = path.substring(0, path.length - _partial.length);
        if (BackupFolder.isOurs(whole) && stat.modified.isBefore(before)) {
          try {
            e.deleteSync();
          } on FileSystemException {
            // Left for the next time.
          }
        }
        continue;
      }
      out.add(DriveItem(path: path, size: stat.size, modified: stat.modified));
    }
    return out;
  }

  @override
  Future<DriveItem?> stat(String path) => _do(() async {
    final s = file(path).statSync();
    if (s.type == FileSystemEntityType.notFound) {
      // Nothing is known of a drive that was unplugged.
      if (!_connected) throw const DriveError(DriveProblem.unreachable);
      return null;
    }
    return DriveItem(path: path, size: s.size, modified: s.modified);
  });

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) => _do(() async {
    final f = file(path);
    if (!f.existsSync()) return null;
    return (bytes: await f.readAsBytes(), rev: '');
  });

  @override
  Future<void> download(String path, File dest) =>
      _do(() => file(path).copy(dest.path));

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) {
    if (ifRev != null) throw UnsupportedError('A folder has no revisions');
    return _put(path, (f) => f.writeAsBytes(bytes, flush: true));
  }

  @override
  Future<String> upload(String path, File source) => _put(path, (f) async {
    // Windows gives a copy the date of the original: one just put in must
    // not look long unused to another device.
    await (await source.copy(f.path)).setLastModified(DateTime.now());
  });

  Future<String> _put(String path, Future<void> Function(File f) fill) =>
      _do(() async {
        final to = file(path);
        await to.parent.create(recursive: true);
        final part = File('${to.path}$_partial');
        try {
          await fill(part);
          await part.rename(to.path);
        } finally {
          if (part.existsSync()) part.deleteSync();
        }
        return '';
      });

  @override
  Future<void> delete(String path) => _do(() async {
    final f = file(path);
    if (f.existsSync()) await f.delete();
  });

  @override
  Future<void> move(String from, String to) =>
      _do(() => file(from).rename(file(to).path));
}
