import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'app_storage.dart';
import 'auto_backup.dart';
import 'backup.dart';
import 'db/library_db.dart' show LibraryDb;

/// There wasn't room for an automatic backup: about how much one [needs],
/// how much is [free], and whether an earlier one is [kept].
typedef NoRoom = ({int needs, int free, bool kept});

/// The room automatic backups take, and may take.
abstract final class BackupSpace {
  /// Left free beside a backup, so it never fills the device.
  @visibleForTesting
  static int spare = 200 * 1024 * 1024;

  /// About how much room making a full backup in [folder] takes, at most:
  /// every file of the library as it is, the copy of its database made
  /// meanwhile, a tenth more, and [spare]. Null with nothing saved.
  static Future<int?> needed() async {
    final root = AppStorage.root?.path;
    if (root == null) return null;
    final size = await Isolate.run(() => _sizeOf(root));
    return size + size ~/ 10 + spare;
  }

  static int _sizeOf(String root) {
    var all = 0;
    for (final e in Directory(root).listSync(recursive: true)) {
      if (e is! File || e.path.endsWith('.tmp')) continue;
      final int size;
      try {
        size = e.lengthSync();
      } on FileSystemException {
        continue; // Gone since it was listed.
      }
      all += size;
      if (e.uri.pathSegments.last.startsWith(LibraryDb.fileName)) all += size;
    }
    return all;
  }

  /// Whether [b] can be opened as a backup: only then may others go.
  static Future<bool> isGood(SavedBackup b) async {
    try {
      await Backups.partsIn(b.file);
      return true;
    } on Object catch (e) {
      debugPrint('Not a whole backup: $e');
      return false;
    }
  }

  /// The automatic backups of [all] (newest first) older than the newest
  /// good one. None when there's no good one: then none may go.
  static Future<List<SavedBackup>> olderIn(List<SavedBackup> all) async {
    final automatic = [
      for (final b in all)
        if (b.automatic) b,
    ];
    for (final (i, b) in automatic.indexed) {
      if (i == automatic.length - 1) break;
      if (await isGood(b)) return automatic.sublist(i + 1);
    }
    return const [];
  }

  /// Deletes [backups]; those that can't be deleted are left.
  static void delete(Iterable<SavedBackup> backups) {
    for (final b in backups) {
      _delete(b.file);
    }
  }

  static void _delete(File f) {
    try {
      f.deleteSync();
    } on FileSystemException catch (e) {
      debugPrint('Could not delete ${f.path}: $e');
    }
  }

  /// Deletes automatic backups left half-written in [folder] when the app
  /// was closed (a day later: another device may share the folder).
  static void clearHalves(Directory folder) {
    final before = DateTime.now().subtract(const Duration(days: 1));
    for (final e in folder.listSync()) {
      if (e is File &&
          AutoBackup.isHalf(e.uri.pathSegments.last) &&
          e.statSync().modified.isBefore(before)) {
        _delete(e);
      }
    }
  }
}
