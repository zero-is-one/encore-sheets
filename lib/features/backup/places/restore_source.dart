import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/known_problem.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../sync/cloud/sync_drive.dart';
import '../../sync/local/fingerprints.dart';
import 'backup_folder.dart';
import 'backup_places.dart';
import 'folder_drive.dart';
import 'library_pack.dart';

/// A file of the backup isn't in the place any more, or isn't what
/// the backup says.
class BackupFileLost implements KnownProblem {
  const BackupFileLost(this.path);

  final String path;

  @override
  String toString() => 'BackupFileLost: $path';
}

/// Where the files of a restore come from.
abstract final class RestoreSource {
  /// Downloads [f] to [to] and checks it's what the backup says.
  static Future<void> fetch(SyncDrive drive, BackupFile f, File to) async {
    final at = BackupFolder.fileAt(f.hash);
    try {
      await drive.download(at, to);
    } on Object {
      if (await drive.stat(at) == null) throw BackupFileLost(f.path);
      rethrow;
    }
    if (await hashFile(to) != f.hash) throw BackupFileLost(f.path);
  }

  /// [f] where it is in [drive], a folder on the disk, once checked as by
  /// [fetch]: one that went bad there can still have its size.
  static Future<File> inPlace(FolderDrive drive, BackupFile f) async {
    final at = BackupFolder.fileAt(f.hash);
    final file = drive.file(at);
    try {
      if (await hashFile(file) == f.hash) return file;
    } on FileSystemException {
      if (await drive.stat(at) != null) rethrow;
    }
    throw BackupFileLost(f.path);
  }

  /// Downloads the [files] of the library itself to [staging]: where each
  /// is now, by its path in the library folder.
  static Future<Map<String, String>> library(
    SyncDrive drive,
    List<BackupFile> files,
    Directory staging,
  ) async {
    final got = <String, String>{};
    for (final (i, f) in files.indexed) {
      final to = File('${staging.path}${Platform.pathSeparator}$i');
      await fetch(drive, f, to);
      if (f.path == LibraryPack.path) {
        final db = File('${to.path}.db');
        await LibraryPack.unpack(to, db);
        got[LibraryDb.fileName] = db.path;
      } else {
        got[f.path] = to.path;
      }
    }
    return got;
  }

  /// Which of [files] are here already, unchanged. Replacements can
  /// preserve both file size and modification time.
  static Future<Set<String>> here(List<BackupFile> files) async {
    final here = <String>{};
    for (final f in files) {
      final local = AppStorage.file(f.path);
      if (local.existsSync() && local.lengthSync() == f.size) {
        try {
          if (await hashFile(local) == f.hash) here.add(f.path);
        } on FileSystemException {
          // An unreadable local copy cannot be reused.
        }
      }
    }
    return here;
  }

  /// Whether files can be asked for in [from] itself: not when its account
  /// is gone or signed out, or its folder is elsewhere now.
  static bool reaches(BackupWhere from) => switch (from.kind) {
    PlaceKind.cloud => !(BackupPlaces.accountOf(from)?.signedOut ?? true),
    PlaceKind.device => true,
    PlaceKind.folder => Directory(from.ref).existsSync(),
  };

  /// Where to get [left] from: [from], or when that's out of reach (its
  /// account was connected again under another id, or its folder is
  /// elsewhere now), another of the [backup]'s places that holds them all.
  /// One that holds only some will do when [from]'s account is gone: `some`
  /// then says which, and the others may be elsewhere yet.
  static Future<({BackupWhere where, Set<BackupFile>? some})?> find(
    BackupPlaces backup,
    BackupWhere? from,
    List<BackupFile> left,
  ) async {
    if (from == null) return null;
    final gone =
        from.kind == PlaceKind.cloud && BackupPlaces.accountOf(from) == null;
    if (reaches(from)) return (where: from, some: null);
    BackupWhere? best;
    var most = <BackupFile>{};
    for (final where in [for (final p in backup.places) p.where]) {
      if (where == from) continue;
      try {
        final folder = await backup.openFolder(where);
        final has = left.where(folder.has).toSet();
        if (has.length == left.length) return (where: where, some: null);
        if (has.length > most.length) (best, most) = (where, has);
      } on Object catch (e) {
        debugPrint('Could not look for the restore’s files: $e');
      }
    }
    return gone && best != null
        ? (where: best, some: most)
        : (where: from, some: null);
  }
}
