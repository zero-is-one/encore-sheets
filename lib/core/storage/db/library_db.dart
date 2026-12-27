import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' show Database;

import '../../known_problem.dart';
import 'search_db.dart';

part 'library_db.g.dart';
part 'library_tables.dart';

/// Uid of the hidden category that holds every score's tags.
const tagsCategory = '#tags';

/// The library's database (`library.db` in the library folder): scores,
/// setlists, libraries, categories and what sync needs. Writes go through
/// one connection at a time; score windows and sync's reader open their
/// own, read-only ([LibraryDb.open] with `readOnly`). WAL mode lets them
/// read while the app writes.
@DriftDatabase(
  tables: [
    Scores,
    ScoreLibraries,
    MusicLibraries,
    Categories,
    CategoryValues,
    ScoreValues,
    Setlists,
    SetlistEntries,
    Tombstones,
    LibraryState,
  ],
)
class LibraryDb extends _$LibraryDb {
  LibraryDb(super.e);

  /// Opens (and creates) [file]. With [background] its queries run on
  /// a background isolate, so the UI never waits on the disk; without,
  /// on this isolate (an isolate that's already in the background, like
  /// sync's reader).
  factory LibraryDb.open(
    File file, {
    bool readOnly = false,
    bool background = true,
  }) {
    void setup(Database db) {
      db.execute('PRAGMA journal_mode = WAL');
      db.execute('PRAGMA synchronous = NORMAL');
      db.execute('PRAGMA foreign_keys = ON');
      db.execute('PRAGMA busy_timeout = 5000');
      if (readOnly) db.execute('PRAGMA query_only = ON');
    }

    return LibraryDb(
      background
          ? NativeDatabase.createInBackground(file, setup: setup)
          : NativeDatabase(file, setup: setup),
    );
  }

  /// An empty database in memory (tests).
  factory LibraryDb.memory() => LibraryDb(NativeDatabase.memory());

  /// Its file name in the library folder.
  static const fileName = 'library.db';

  /// The version of its tables.
  static const version = 6;

  /// Whether the database file [f] (one nothing has open) was written by a
  /// newer version of the app, going by its header (`user_version`).
  static bool isNewer(File f) {
    if (!f.existsSync()) return false;
    final open = f.openSync();
    try {
      final head = open.readSync(64);
      return head.length == 64 &&
          String.fromCharCodes(head, 0, 15) == 'SQLite format 3' &&
          ByteData.sublistView(head).getInt32(60) > version;
    } finally {
      open.closeSync();
    }
  }

  @override
  int get schemaVersion => version;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX score_values_by_value ON score_values (value_id)',
      );
      await customStatement(
        'CREATE INDEX score_libraries_by_library '
        'ON score_libraries (library_uid)',
      );
      await createSearchTables();
    },
    onUpgrade: (m, from, to) async {
      // Its tables would stay as they are but be taken for this version's,
      // and the next update would then fail on them.
      if (from > to) throw const BackupTooNew();
      // 2: the search indexes (filled as scores are saved and read).
      if (from < 2) await createSearchTables();
      // 3: page text rows numbered by score and page ([SearchDb.pageRowId]).
      if (from == 2) await resetPageText();
      // 4: setlist folders.
      if (from < 4) await m.addColumn(musicLibraries, musicLibraries.folders);
      // 5: setlists in the Trash.
      if (from < 5) await m.addColumn(setlists, setlists.trashedAt);
      // 6: notes that belong to a setlist.
      if (from < 6) {
        await m.addColumn(setlists, setlists.notesColor);
        await m.addColumn(setlists, setlists.stickies);
      }
    },
  );

  /// Writes a consistent copy of the whole database to [to] (for
  /// backups), while the app keeps working.
  Future<void> copyTo(File to) async {
    if (to.existsSync()) to.deleteSync();
    // A read-only connection refuses even this, which writes only [to].
    final locked = (await customSelect(
      'PRAGMA query_only',
    ).getSingle()).data.values.first;
    if (locked == 1) await customStatement('PRAGMA query_only = OFF');
    try {
      await customStatement('VACUUM INTO ?', [to.path]);
    } finally {
      if (locked == 1) await customStatement('PRAGMA query_only = ON');
    }
  }

  /// Runs [read] on the database as it is now, whatever other connections
  /// save meanwhile. (A drift transaction is one for writing, which a
  /// read-only connection can't begin.)
  Future<T> reading<T>(Future<T> Function() read) async {
    await customStatement('BEGIN');
    try {
      return await read();
    } finally {
      await customStatement('COMMIT');
    }
  }

  /// Goes up each time any connection commits a change: a reader can tell
  /// whether the app saved since it last looked.
  Future<int> dataVersion() async {
    final row = await customSelect('PRAGMA data_version').getSingle();
    return row.read<int>('data_version');
  }
}
