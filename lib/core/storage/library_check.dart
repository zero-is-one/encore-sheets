import 'dart:io';
import 'dart:isolate';

import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:sqlite3/sqlite3.dart';

import '../known_problem.dart';
import '../library/library.dart';
import 'app_storage.dart';

/// Finding damage in the library's database. A full check reads the whole
/// file, so it runs in the background once a day (before the daily
/// snapshot). When it finds damage it leaves a mark, and the next launch
/// checks again before opening the library: nobody is interrupted while
/// playing.
abstract final class LibraryCheck {
  static File? get _mark {
    final root = AppStorage.root;
    return root == null
        ? null
        : File('${root.parent.path}${Platform.pathSeparator}library-suspect');
  }

  /// The last check found damage.
  static bool get suspect => _mark?.existsSync() ?? false;

  static set suspect(bool value) {
    final f = _mark;
    if (f == null) return;
    if (value) {
      f.writeAsStringSync('');
    } else if (f.existsSync()) {
      f.deleteSync();
    }
  }

  /// What's wrong inside the database file [db], checked in a background
  /// isolate; null when it's sound. The search indexes are left out: they
  /// hold nothing of their own. Throws when it can't be read for another
  /// reason (in use, no access).
  static Future<String?> problemIn(File db) {
    final path = db.path;
    return Isolate.run(() => _problem(path));
  }

  static String? _problem(String path) {
    Database? db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly)
        ..execute('PRAGMA busy_timeout = 5000');
      final tables = db.select(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'score_search%' AND name NOT LIKE 'page_text%' "
        r"AND name NOT LIKE 'sqlite\_%' ESCAPE '\'",
      );
      if (!tables.any((t) => t['name'] == 'scores')) return 'no scores table';
      for (final t in tables) {
        final found = db.select('PRAGMA quick_check("${t['name']}")');
        final said = '${found.first.values.first}';
        if (said != 'ok') return said;
      }
      return null;
    } on SqliteException catch (e) {
      if (!isDamage(e)) rethrow;
      return 'SqliteException(${e.extendedResultCode}): ${e.message}';
    } finally {
      db?.close();
    }
  }

  /// Whether the sound database file [db], a copy nothing has open, holds a
  /// library the app can read: one without its state opens as if nothing
  /// had ever been saved, and one with a value that can't be read not at
  /// all. Brings it up to this version of the app.
  static Future<bool> hasLibrary(File db) async {
    if (!_hasState(db)) return false;
    try {
      await Library.readFrom(db, copy: true);
      return true;
    } on Object catch (e) {
      if (!isDamage(e)) rethrow;
      return false;
    }
  }

  static bool _hasState(File db) {
    final base = sqlite3.open(db.path, mode: OpenMode.readOnly);
    try {
      return base
          .select("SELECT 1 FROM library_state WHERE key = 'state'")
          .isNotEmpty;
    } on SqliteException {
      return false;
    } finally {
      base.close();
    }
  }

  /// Whether [e] says SQLite found damage in a file it was reading.
  static bool isCorrupt(Object e) => switch (e) {
    DriftRemoteException(:final remoteCause) => isCorrupt(remoteCause),
    SqliteException(:final resultCode) => resultCode == SqlError.SQLITE_CORRUPT,
    _ => false,
  };

  /// Whether [e], thrown while opening or reading the library, means its
  /// file is damaged, and not that it couldn't be reached just now (in
  /// use, no access, a full disk).
  static bool isDamage(Object e) => switch (e) {
    DriftRemoteException(:final remoteCause) => isDamage(remoteCause),
    SqliteException(:final resultCode) => !const {
      SqlError.SQLITE_PERM,
      SqlError.SQLITE_BUSY,
      SqlError.SQLITE_LOCKED,
      SqlError.SQLITE_NOMEM,
      SqlError.SQLITE_READONLY,
      SqlError.SQLITE_IOERR,
      SqlError.SQLITE_FULL,
      SqlError.SQLITE_CANTOPEN,
    }.contains(resultCode),
    FileSystemException() || BackupTooNew() => false,
    _ => true,
  };
}
