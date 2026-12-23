import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:sqlite3/sqlite3.dart';

import '../error_log.dart';
import '../known_problem.dart';
import '../library/library.dart';
import '../models/score.dart';
import '../unseen_problem.dart';
import 'app_storage.dart';
import 'backup.dart';
import 'backup_parts.dart';
import 'db/library_db.dart' show LibraryDb;
import 'library_arrival.dart';
import 'library_check.dart';
import 'library_replaced.dart';
import 'restore_files.dart';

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

/// What the damaged database still says about a score.
typedef _Known = ({String uid, String title, String composer, int pages});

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
      if ((!_db.existsSync() || _db.lengthSync() == 0) && _pdfs().isNotEmpty) {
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
    final fresh = File('${_base.path}${_sep}library-recovered.db');
    _delete(fresh);
    try {
      final zip = copy.path;
      final to = fresh.path;
      await Isolate.run(() => _unpackDb(zip, to));
      final problem = await LibraryCheck.problemIn(fresh);
      if (problem != null) throw DamagedCopy(problem);
      final aside = _makeAside();
      final root = AppStorage.root!.path;
      await Isolate.run(() => _putFiles(zip, root, aside));
      _moveDbTo(aside);
      LibraryArrival.leave();
      fresh.renameSync(_db.path);
      return await _reopen(aside, nameFor);
    } finally {
      _delete(fresh);
    }
  }

  /// Starts a new library holding every PDF still on this device, without
  /// markings or setlists, for when there's no copy to go back to.
  static Future<Recovered> rebuildFromPdfs({
    required String Function(int id) nameFor,
  }) async {
    await _close();
    final aside = _makeAside();
    _moveDbTo(aside);
    return _reopen(aside, nameFor);
  }

  static void _delete(File db) {
    for (final end in ['', '-wal', '-shm', '-journal']) {
      final f = File('${db.path}$end');
      if (f.existsSync()) f.deleteSync();
    }
  }

  static String _makeAside() {
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '.');
    final dir = Directory('${_base.path}${_sep}damaged$_sep$stamp')
      ..createSync(recursive: true);
    // Backups keep the last copy of the library that's going.
    LibraryReplaced.add(_base.path, DateTime.now());
    return dir.path;
  }

  static void _moveDbTo(String aside) {
    for (final f in _dbFiles()) {
      f.renameSync('$aside$_sep${f.uri.pathSegments.last}');
    }
  }

  static Future<Recovered> _reopen(
    String aside,
    String Function(int id) nameFor,
  ) async {
    LibraryCheck.suspect = false;
    try {
      AppStorage.openDatabase();
      await Library.load();
      final added = await _addLostPdfs(aside, nameFor);
      await AppStorage.flush();
      return (scores: Library.shared.scores.length, fromPdfs: added);
    } on Object {
      await _close();
      rethrow;
    }
  }

  /// Adds a score, under its old id, for each PDF the library doesn't
  /// know. Left alone, the next import would take the id and write over
  /// the file.
  static Future<int> _addLostPdfs(
    String aside,
    String Function(int id) nameFor,
  ) async {
    final lib = Library.shared;
    final ids = {
      for (final s in lib.scores) s.id,
      for (final t in lib.trash) t.score.id,
    };
    final uids = {
      for (final s in lib.scores) s.uid,
      for (final t in lib.trash) t.score.uid,
    };
    final lost = {
      for (final e in _pdfs().entries)
        if (!ids.contains(e.key)) e.key: e.value,
    };
    if (lost.isEmpty) return 0;
    final old = '$aside$_sep${LibraryDb.fileName}';
    final known = await Isolate.run(() => _salvage(old));
    final scores = <Score>[];
    for (final MapEntry(key: id, value: file) in lost.entries) {
      final k = known[id];
      scores.add(
        Score(
          id: id,
          uid: k == null || !uids.add(k.uid) ? '' : k.uid,
          title: k?.title ?? nameFor(id),
          composer: k?.composer ?? '',
          pages: k?.pages ?? await _countPages(file),
          addedAt: DateTime.now(),
          file: 'scores/$id.pdf',
        ),
      );
    }
    lib.batch(() => scores.forEach(lib.add));
    return scores.length;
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

  /// What can still be read of the scores in the damaged database at
  /// [path]: from the first on until the damage, then from the last back.
  static Map<int, _Known> _salvage(String path) {
    final out = <int, _Known>{};
    if (!File(path).existsSync()) return out;
    Database? db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly);
      for (final order in ['ASC', 'DESC']) {
        try {
          final rows = db.prepare(
            'SELECT id, uid, title, composer, pages FROM scores '
            'ORDER BY id $order',
          );
          try {
            final cursor = rows.selectCursor();
            while (cursor.moveNext()) {
              if (cursor.current.values case [
                final int id,
                final String uid,
                final String title,
                final String composer,
                final int pages,
              ]) {
                out[id] = (
                  uid: uid,
                  title: title,
                  composer: composer,
                  pages: pages < 1 ? 1 : pages,
                );
              }
            }
          } finally {
            rows.close();
          }
        } on Object {
          // The damage starts here.
        }
      }
    } on Object {
      // Nothing can be read.
    } finally {
      db?.close();
    }
    return out;
  }

  /// Unpacks the database in the backup [zip] to [to].
  static Future<void> _unpackDb(String zip, String to) async {
    final input = InputFileStream(zip);
    try {
      final a = ZipDecoder().decodeStream(input);
      final db = a.findFile(LibraryDb.fileName);
      if (db == null || a.findFile('backup.json') == null) {
        throw const FormatException("That file isn't an Encore backup");
      }
      _write(db, to);
      if (LibraryDb.isNewer(File(to))) throw const BackupTooNew();
    } finally {
      await input.close();
    }
  }

  /// Puts the other files of the backup [zip] in [root], but for this
  /// device's own and its settings (the shared layers aside). A file
  /// that's there already is left when it's the same, else moved to
  /// [aside].
  static Future<void> _putFiles(String zip, String root, String aside) async {
    final input = InputFileStream(zip);
    try {
      for (final f in ZipDecoder().decodeStream(input).files) {
        final rel = f.name.replaceAll(r'\', '/');
        if (!f.isFile || rel == LibraryDb.fileName) continue;
        if (!BackupContents.isInside(rel)) continue;
        if (BackupContents.deviceOnly.contains(rel)) continue;
        final here = File('$root/$rel');
        if (here.existsSync()) {
          if (rel == BackupContents.prefsFile) {
            // The shared layers go with the ink being restored.
            final merged = BackupContents.mergePrefs(
              here.readAsBytesSync(),
              f.content,
              const {},
            );
            if (merged != null) here.writeAsBytesSync(merged);
            continue;
          }
          if (BackupContents.partOf(rel) != null) continue;
          if (here.lengthSync() == f.size &&
              getCrc32(here.readAsBytesSync()) == f.crc32) {
            continue;
          }
          final old = File('$aside/$rel')..parent.createSync(recursive: true);
          here.renameSync(old.path);
        }
        here.parent.createSync(recursive: true);
        _write(f, here.path);
      }
    } finally {
      await input.close();
    }
  }

  static void _write(ArchiveFile f, String to) {
    final out = OutputFileStream(to);
    try {
      f.writeContent(out);
    } finally {
      out.closeSync();
    }
  }
}
