import 'dart:async';

import '../error_log.dart';
import '../library/library.dart';
import 'app_storage.dart';
import 'backup.dart';
import 'backup_parts.dart';
import 'db/library_db.dart' show LibraryDb;
import 'library_check.dart';
import 'library_lock.dart';
import 'save_trouble.dart';

/// One snapshot of the library a day (no PDFs or recordings, so it's
/// small), to go back to if the library is ever damaged. The library is
/// checked first: a damaged one is never snapshotted, so the good
/// snapshots stay.
abstract final class DailySnapshot {
  static Timer? _launch;
  static Timer? _timer;
  static bool _running = false;

  /// Takes today's snapshot two minutes after launch (after an automatic
  /// backup has begun), and looks again every half hour.
  static void start() {
    Backups.clearCopies();
    _launch ??= Timer(const Duration(minutes: 2), () => unawaited(runIfDue()));
    _timer ??= Timer.periodic(
      const Duration(minutes: 30),
      (_) => unawaited(runIfDue()),
    );
  }

  /// Takes today's snapshot if there's none yet and the library is sound.
  static Future<void> runIfDue({DateTime? now}) async {
    if (_running || !AppStorage.persistent || AppStorage.readOnly) return;
    _running = true;
    try {
      // Not while a restore has the library closed.
      await LibraryLock.run(() => _take(now ?? DateTime.now()));
    } on Object catch (e, stack) {
      ErrorLog.record('daily snapshot', e, stack);
    } finally {
      _running = false;
    }
  }

  static Future<void> _take(DateTime t) async {
    // Nothing to keep, and it would push out a snapshot that holds some.
    if (Library.shared.scores.isEmpty) return;
    // A full device: what room there is goes to saving.
    if (SaveTrouble.shared.active) return;
    final today = DateTime(t.year, t.month, t.day);
    final tomorrow = DateTime(t.year, t.month, t.day + 1);
    final taken = await Backups.snapshots();
    if (taken.any(
      (s) =>
          s.reason == Backups.daily &&
          !s.taken.isBefore(today) &&
          // One dated later was taken while the clock was ahead.
          s.taken.isBefore(tomorrow),
    )) {
      return;
    }
    await AppStorage.flush();
    final problem = await LibraryCheck.problemIn(
      AppStorage.file(LibraryDb.fileName),
    );
    LibraryCheck.suspect = problem != null;
    if (problem != null) {
      ErrorLog.record('daily check', StateError(problem));
      return;
    }
    await Backups.snapshot(Backups.daily, include: BackupContents.light());
  }
}
