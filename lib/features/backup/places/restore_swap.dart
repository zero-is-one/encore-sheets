import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/device_id.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/recovery_plan.dart';
import '../../import/paper/own_papers.dart';
import '../../reader/practice/audio_library.dart';
import 'backup_folder.dart';

/// A PDF of the replaced library that's to be deleted, as it was then:
/// another one written under its name since isn't it.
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

  /// A file of one score's own audio, by its id.
  static final _recording = RegExp(r'^audio/(\d+)/');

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
  /// the Trash, or a paper of the user's own. By its uid, and for a score
  /// also by when it was added: a sync may give it another uid.
  static Map<String, List<String>> owners() {
    final library = Library.shared;
    return {
      for (final s in [
        ...library.scores,
        for (final t in library.trash) t.score,
      ])
        ?s.file: [
          if (s.uid.isNotEmpty) s.uid,
          ?s.addedAt?.toUtc().toIso8601String(),
        ],
      for (final p in OwnPapers.papersIn(
        AppStorage.read(OwnPapers.doc) ?? const {},
      ))
        p.file: [p.uid],
    };
  }

  /// Whether [path] is the PDF of a score that's gone, also from the Trash,
  /// or a recording of one that the audio library doesn't have.
  static bool isErased(String path) {
    final library = Library.shared;
    if (_recording.firstMatch(path)?[1] case final id?) {
      return library.tryById(int.parse(id)) == null &&
          AudioLibrary.shared.byFile(path) == null;
    }
    return RecoveryPlan.isOwn(path) &&
        !library.scores.any((s) => s.file == path) &&
        !library.trash.any((t) => t.score.file == path);
  }

  /// PDFs this device's own backup [copy] couldn't read, and whose they are.
  static Map<String, List<String>> unlisted(BackupCopy copy) {
    if (copy.deviceId != DeviceId.current) return const {};
    final listed = {for (final f in copy.files) f.path};
    return {
      for (final e in owners().entries)
        if (!listed.contains(e.key)) e.key: e.value,
    };
  }

  /// The PDFs in [spare] (path and whose it was before the restore) that are
  /// still that score's: the backup lacks them, so there may be no other.
  static Set<String> stillOwned(Map<String, List<String>> spare) {
    if (spare.isEmpty) return const {};
    final now = owners();
    return {
      for (final MapEntry(key: path, value: whose) in spare.entries)
        if ((now[path] ?? const []).any(whose.contains) &&
            AppStorage.file(path).existsSync())
          path,
    };
  }

  /// The PDFs here but [keep], as they are now.
  static List<StaleFile> others(Set<String> keep) {
    final root = AppStorage.root!;
    final out = <StaleFile>[];
    for (final e in root.listSync(recursive: true)) {
      if (e is! File || !e.path.toLowerCase().endsWith('.pdf')) continue;
      final path = e.path
          .substring(root.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (keep.contains(path)) continue;
      final stat = e.statSync();
      out.add((
        path: path,
        size: stat.size,
        modified: stat.modified.millisecondsSinceEpoch,
      ));
    }
    return out;
  }

  /// The PDFs that were here before the restored library was put in place,
  /// which is when [marker] came: none written since. (On Windows a copy has
  /// the date of its original, but [FileStat.changed] is when it was made.)
  static List<StaleFile> older() {
    final staged = File('${_staging.path}/$marker');
    final at = (_marker.existsSync() ? _marker : staged).statSync().modified;
    return [
      for (final f in others(const {}))
        if (AppStorage.file(f.path).statSync() case final s
            when s.modified.isBefore(at) &&
                (!Platform.isWindows || s.changed.isBefore(at)))
          f,
    ];
  }

  /// Deletes the replaced library's PDFs, all but [keep]: a score of the
  /// restored one may have the same file name, and would show the other's
  /// music. With [going], what [others] gave before the swap, only those as
  /// they were then: one that came since is the user's. Returns those that
  /// couldn't be deleted (open in the reader, on Windows).
  static List<StaleFile> clearOthers(
    Set<String> keep, {
    List<StaleFile>? going,
  }) {
    final was = going?.toSet();
    final stale = <StaleFile>[];
    for (final f in others(keep)) {
      if (was != null && !was.contains(f)) continue;
      try {
        delete(AppStorage.file(f.path));
      } on FileSystemException catch (error) {
        debugPrint('Deleted later: ${f.path} ($error)');
        stale.add(f);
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
