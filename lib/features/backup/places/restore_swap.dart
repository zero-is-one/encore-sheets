import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../import/paper/own_papers.dart';

/// A PDF of the replaced library that couldn't be deleted (open in the
/// reader, on Windows), as it was then: another one written under its
/// name since isn't it.
typedef StaleFile = ({String path, int size, int modified});

/// The step of a restore that can't be taken back: another library's
/// database put in place, and the replaced one's PDFs deleted. Each part
/// can be done again, so a restore the app was closed in the middle of is
/// finished at the next launch.
abstract final class RestoreSwap {
  /// A file that comes with the restored library, right after its database:
  /// it says which restore is in place.
  static const marker = 'restore.token';

  /// Deletes a file; replaced in tests, by one that says it's open.
  @visibleForTesting
  static void Function(File f) delete = _delete;
  static void _delete(File f) => f.deleteSync();

  @visibleForTesting
  static void resetDelete() => delete = _delete;

  static File get _marker => AppStorage.file(marker);

  /// Where [Backups.restoreFile] unpacks before it moves the files in.
  static Directory get _staging =>
      Directory('${AppStorage.root!.path}.restoring');

  /// Whether the library of the restore [token] is the one in place. If
  /// the app was closed while its files were moved in, the rest are moved
  /// now.
  static bool done(String token) {
    if (_says(_marker, token)) {
      _moveRest();
      return true;
    }
    // Between moving the database in and the marker after it.
    if (!_says(File('${_staging.path}/$marker'), token) ||
        File('${_staging.path}/${LibraryDb.fileName}').existsSync()) {
      return false;
    }
    _moveRest();
    return true;
  }

  static bool _says(File f, String token) {
    try {
      return f.existsSync() && f.readAsStringSync() == token;
    } on FileSystemException {
      return false;
    }
  }

  static void _moveRest() {
    if (!_staging.existsSync()) return;
    try {
      for (final e in _staging.listSync(recursive: true)) {
        if (e is! File) continue;
        final to = AppStorage.file(
          e.path
              .substring(_staging.path.length + 1)
              .replaceAll(Platform.pathSeparator, '/'),
        );
        to.parent.createSync(recursive: true);
        e.renameSync(to.path);
      }
      _staging.deleteSync(recursive: true);
    } on FileSystemException catch (e) {
      debugPrint('Could not move all of the restored library in: $e');
    }
  }

  static void removeMarker() {
    try {
      if (_marker.existsSync()) _marker.deleteSync();
    } on FileSystemException catch (e) {
      // It only matters to the restore it names, which is over.
      debugPrint('Could not delete $marker: $e');
    }
  }

  /// Whose each PDF of this library is, by its path: a score's, also one in
  /// the Trash, or a paper of the user's own.
  static Map<String, String> owners() {
    final library = Library.shared;
    return {
      for (final s in [
        ...library.scores,
        for (final t in library.trash) t.score,
      ])
        if (s.file case final file? when s.uid.isNotEmpty) file: s.uid,
      for (final p in OwnPapers.papersIn(
        AppStorage.read(OwnPapers.doc) ?? const {},
      ))
        p.file: p.uid,
    };
  }

  /// The PDFs in [spare] (path and whose it was before the restore) that are
  /// still that score's: the backup lacks them, so there may be no other.
  static Set<String> stillOwned(Map<String, String> spare) {
    if (spare.isEmpty) return const {};
    final now = owners();
    return {
      for (final MapEntry(key: path, value: uid) in spare.entries)
        if (now[path] == uid && AppStorage.file(path).existsSync()) path,
    };
  }

  /// Deletes the replaced library's PDFs, all but [keep]: a score of the
  /// restored one may have the same file name, and would show the other's
  /// music. Returns those that couldn't be deleted.
  static List<StaleFile> clearOthers(Set<String> keep) {
    final root = AppStorage.root!;
    final stale = <StaleFile>[];
    for (final e in root.listSync(recursive: true)) {
      if (e is! File || !e.path.toLowerCase().endsWith('.pdf')) continue;
      final path = e.path
          .substring(root.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (keep.contains(path)) continue;
      try {
        delete(e);
      } on FileSystemException catch (error) {
        debugPrint('Deleted later: $path ($error)');
        final stat = e.statSync();
        stale.add((
          path: path,
          size: stat.size,
          modified: stat.modified.millisecondsSinceEpoch,
        ));
      }
    }
    return stale;
  }

  /// Tries again to delete [stale] files; the ones that still can't be.
  static List<StaleFile> retry(List<StaleFile> stale) {
    final left = <StaleFile>[];
    for (final s in stale) {
      final f = AppStorage.file(s.path);
      final stat = f.statSync();
      if (stat.type == FileSystemEntityType.notFound ||
          stat.size != s.size ||
          stat.modified.millisecondsSinceEpoch != s.modified) {
        continue;
      }
      try {
        delete(f);
      } on FileSystemException {
        left.add(s);
      }
    }
    return left;
  }

  /// New names for the restored scores whose file is one of [stale]: they
  /// must not show it, nor wait for it to close.
  static Map<String, String> renames(List<StaleFile> stale, String token) {
    final paths = {for (final s in stale) s.path};
    return {
      for (final s in Library.shared.scores)
        if (paths.contains(s.file)) s.file!: 'scores/${s.id}-$token.pdf',
    };
  }

  /// Gives the library's scores the names in [renames].
  static void rename(Map<String, String> renames) {
    final library = Library.shared;
    final moved = [
      for (final s in library.scores)
        if (renames[s.file] case final to?) s.copyWith(file: to),
    ];
    if (moved.isNotEmpty) library.updateAll(moved);
  }
}
