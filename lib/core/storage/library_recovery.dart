import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../error_log.dart';
import '../known_problem.dart';
import '../library/library.dart';
import '../models/score.dart';
import '../unseen_problem.dart';
import 'app_storage.dart';
import 'backup.dart';
import 'db/library_db.dart' show LibraryDb;
import 'library_arrival.dart';
import 'library_check.dart';
import 'library_recovery_files.dart';
import 'library_replaced.dart';
import 'restore_files.dart';
import 'save_trouble.dart';

/// Why the library didn't open: its database is damaged, or gone while
/// its PDFs are still here, or can't be reached just now (in use, no
/// access, a full disk).
enum LibraryTrouble { damaged, missing, unreachable }

/// The library didn't open at launch. [canOpenAnyway]: the daily check
/// found damage, but the library may still open.
class LibraryFailure {
  const LibraryFailure(this.trouble, this.error, {this.canOpenAnyway = false});

  final LibraryTrouble trouble;
  final Object error;
  final bool canOpenAnyway;
}

/// What made a copy of the library ([RecoveryCopy]).
enum RecoveryKind { daily, beforeSync, beforeRestore, automatic, manual }

/// A copy of the library to go back to, a snapshot or a backup: [open]
/// gives it as a backup file.
typedef RecoveryCopy = ({
  DateTime made,
  RecoveryKind kind,
  int scores,
  Future<File> Function() open,
});

/// The library after a recovery: its scores, and how many of them were
/// added back from their PDF alone ([fromPdfs]).
typedef Recovered = ({int scores, int fromPdfs});

/// A copy turned out to be damaged as well.
class DamagedCopy implements KnownProblem {
  const DamagedCopy(this.problem);

  final String problem;

  @override
  String toString() => 'DamagedCopy: $problem';
}

/// Opening the library at launch, and getting it back when it doesn't
/// open. Nothing is ever deleted: the damaged database, and each file a
/// copy replaces, are moved to `damaged/<time>` beside the library folder.
abstract final class LibraryRecovery {
  static final _sep = Platform.pathSeparator;

  static File get _db => AppStorage.file(LibraryDb.fileName);

  static Directory get _base => AppStorage.root!.parent;

  /// Opens storage and loads the library; null when it worked. [anyway]
  /// skips the check asked for by [LibraryCheck.suspect].
  static Future<LibraryFailure?> open({
    Directory? dir,
    bool anyway = false,
  }) async {
    try {
      await AppStorage.locate(dir: dir);
      if (!AppStorage.readOnly) RestoreFiles(AppStorage.root!.path).finish();
      ErrorLog.openIn(_base);
      UnseenProblem.openIn(_base);
      // Looked at first: opening it would make a new, empty library.
      if (AppStorage.databaseMissing && _pdfs().isNotEmpty) {
        return _failed(
          LibraryTrouble.missing,
          StateError('library.db is missing or empty'),
        );
      }
      if (LibraryCheck.suspect && !anyway) {
        final problem = await LibraryCheck.problemIn(_db);
        if (problem != null) {
          return _failed(
            LibraryTrouble.damaged,
            StateError(problem),
            canOpenAnyway: true,
          );
        }
        LibraryCheck.suspect = false;
      }
      if (LibraryDb.isNewer(_db)) throw const BackupTooNew();
      AppStorage.openDatabase();
      await Library.load();
      await _arrive();
      return null;
    } on Object catch (e, stack) {
      await _close();
      return _failed(
        LibraryCheck.isDamage(e)
            ? LibraryTrouble.damaged
            : LibraryTrouble.unreachable,
        e,
        stack: stack,
      );
    }
  }

  static LibraryFailure _failed(
    LibraryTrouble trouble,
    Object error, {
    StackTrace? stack,
    bool canOpenAnyway = false,
  }) {
    ErrorLog.record('opening the library', error, stack);
    return LibraryFailure(trouble, error, canOpenAnyway: canOpenAnyway);
  }

  /// Lets go of the database file, whatever state opening it left.
  static Future<void> _close() async {
    try {
      await Library.close();
    } on Object catch (e) {
      debugPrint('Could not close the library: $e');
    }
    AppStorage.closeDatabase();
  }

  /// Lists the backups in the places this device reaches without the
  /// library open (set at launch by the backup feature).
  static Future<List<RecoveryCopy>> Function()? backups;

  /// The copies on this device that hold any scores, newest first.
  static Future<List<RecoveryCopy>> copies() async {
    final out = <RecoveryCopy>[
      for (final s in await Backups.snapshots())
        if (s.scores > 0)
          (
            open: () async => s.file,
            made: s.taken,
            kind: switch (s.reason) {
              Backups.daily => RecoveryKind.daily,
              Backups.beforeSync => RecoveryKind.beforeSync,
              _ => RecoveryKind.beforeRestore,
            },
            scores: s.scores,
          ),
    ];
    try {
      out.addAll(await backups?.call() ?? const []);
    } on Object catch (e, stack) {
      ErrorLog.record('listing backups', e, stack);
    }
    return out..sort((a, b) => b.made.compareTo(a.made));
  }

  /// The library's PDFs on this device, by score id.
  static Map<int, File> _pdfs() {
    final dir = Directory('${AppStorage.root!.path}${_sep}scores');
    if (!dir.existsSync()) return const {};
    return {
      for (final e in dir.listSync())
        if (e is File)
          if (_pdfName.firstMatch(e.uri.pathSegments.last) case final m?)
            int.parse(m[1]!): e,
    };
  }

  static final _pdfName = RegExp(r'^(\d+)\.pdf$');

  static int get pdfCount => _pdfs().length;

  /// Whether there's a damaged database to save for support.
  static bool get hasDamagedFile => _db.existsSync() && _db.lengthSync() > 0;

  /// Zips the damaged database at [out].
  static Future<void> saveDamaged(File out) {
    final paths = [for (final f in _dbFiles()) f.path];
    final to = out.path;
    return Isolate.run(() => _zip(to, paths));
  }

  static Future<void> _zip(String out, List<String> paths) async {
    final zip = ZipFileEncoder()..create(out);
    try {
      for (final p in paths) {
        await zip.addFile(File(p));
      }
    } finally {
      await zip.close();
    }
  }

  static List<File> _dbFiles() => [
    for (final end in ['', '-wal', '-shm'])
      if (File('${_db.path}$end') case final f when f.existsSync()) f,
  ];

  /// Goes back to [copy] (a snapshot or a backup). It's unpacked and
  /// checked before anything is touched, so a bad copy changes nothing
  /// ([DamagedCopy], or a [FormatException] when it's no backup at all).
  /// This device's settings stay, and so do its PDFs: those of scores the
  /// copy doesn't know come back as scores of their own, named as the
  /// damaged library still names them, else by [nameFor].
  static Future<Recovered> restore(
    File copy, {
    required String Function(int id) nameFor,
  }) async {
    await _close();
    final zip = copy.path;
    return _replace(zip, (fresh) async {
      final to = fresh.path;
      await Isolate.run(() => RecoveryFiles.unpackDb(zip, to));
      final problem = await LibraryCheck.problemIn(fresh);
      if (problem != null) throw DamagedCopy(problem);
    }, nameFor);
  }

  /// Starts a new library holding every PDF still on this device, without
  /// markings or setlists, for when there's no copy to go back to.
  static Future<Recovered> rebuildFromPdfs({
    required String Function(int id) nameFor,
  }) async {
    await _close();
    return _replace(null, (fresh) async {
      final db = LibraryDb.open(fresh, background: false);
      try {
        // Makes its tables.
        await db.customSelect('SELECT 1').get();
      } finally {
        await db.close();
      }
    }, nameFor);
  }

  /// Puts the database [make] writes in place of the damaged one, with the
  /// other files of the backup [zip], and opens it.
  static Future<Recovered> _replace(
    String? zip,
    Future<void> Function(File fresh) make,
    String Function(int id) nameFor,
  ) async {
    final fresh = File('${_base.path}${_sep}library-recovered.db');
    _delete(fresh);
    try {
      await make(fresh);
      final arrival = LibraryArrival(
        aside: DateTime.now().toIso8601String().replaceAll(':', '.'),
        pdfs: await _named(nameFor),
      );
      final root = AppStorage.root!.path;
      final db = fresh.path;
      // Backups keep the last copy of the library that's going.
      final base = _base.path;
      final now = DateTime.now();
      LibraryReplaced.add(base, now);
      try {
        await Isolate.run(
          () =>
              RecoveryFiles.putIn(root, fresh: db, zip: zip, arrival: arrival),
        );
      } on Object {
        LibraryReplaced.remove(base, now);
        rethrow;
      }
    } finally {
      _delete(fresh);
    }
    LibraryCheck.suspect = false;
    try {
      AppStorage.openDatabase();
      await Library.load();
      final added = await _arrive();
      return (scores: Library.shared.scores.length, fromPdfs: added);
    } on Object {
      await _close();
      rethrow;
    }
  }

  static void _delete(File db) {
    for (final end in ['', '-wal', '-shm', '-journal']) {
      final f = File('${db.path}$end');
      if (f.existsSync()) f.deleteSync();
    }
  }

  /// This device's PDFs, named as the damaged library still names them, else
  /// by [nameFor].
  static Future<List<DevicePdf>> _named(String Function(int id) nameFor) async {
    final old = _db.path;
    final known = await Isolate.run(() => RecoveryFiles.salvage(old));
    return [
      for (final MapEntry(key: id, value: file) in _pdfs().entries)
        (
          id: id,
          path: 'scores/${file.uri.pathSegments.last}',
          uid: known[id]?.uid ?? '',
          title: known[id]?.title ?? nameFor(id),
          composer: known[id]?.composer ?? '',
          pages: known[id]?.pages ?? await _countPages(file),
        ),
    ];
  }

  /// Finishes a recovery whose library was just opened, here or at the next
  /// launch when the app was closed before: adds a score for each PDF of
  /// this device the library doesn't know, and returns how many. Left
  /// alone, the next import would take the id and write over the file.
  static Future<int> _arrive() async {
    final arrival = LibraryArrival.read(AppStorage.root!.path);
    if (arrival?.aside == null) return 0;
    final lib = Library.shared;
    final ids = {
      for (final s in lib.scores) s.id,
      for (final t in lib.trash) t.score.id,
    };
    final uids = {
      for (final s in lib.scores) s.uid,
      for (final t in lib.trash) t.score.uid,
    };
    final lost = [
      for (final p in arrival!.pdfs)
        if (!ids.contains(p.id) && AppStorage.file(p.path).existsSync())
          Score(
            id: p.id,
            uid: p.uid.isEmpty || !uids.add(p.uid) ? '' : p.uid,
            title: p.title,
            composer: p.composer,
            pages: p.pages ?? 1,
            addedAt: DateTime.now(),
            file: p.path,
          ),
    ];
    if (lost.isNotEmpty) lib.batch(() => lost.forEach(lib.add));
    await AppStorage.flush();
    if (!SaveTrouble.shared.unsaved &&
        !RestoreFiles(AppStorage.root!.path).unfinished) {
      LibraryArrival.done();
    }
    return lost.length;
  }

  static Future<int> _countPages(File pdf) async {
    try {
      final doc = await PdfDocument.openFile(pdf.path);
      final n = doc.pages.length;
      await doc.dispose();
      return n;
    } on Object {
      return 1;
    }
  }
}
