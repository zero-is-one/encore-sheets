import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/db/search_db.dart';

/// The library's database as a backup holds it: compressed, and without
/// the text read from the PDFs, which the app reads again after a restore
/// (`PageTextIndex`). It goes up whole after every change, so it's kept
/// small. (Backups made before this hold it as it is, as
/// [LibraryDb.fileName].)
abstract final class LibraryPack {
  /// Its path inside a backup.
  static const path = '${LibraryDb.fileName}.gz';

  /// Whether [p], a path inside a backup, is the library itself, packed
  /// or not.
  static bool isLibrary(String p) => p == path || p == LibraryDb.fileName;

  /// Packs [copy], a copy of the database that nothing else uses (its
  /// page text is taken out), in its place.
  static Future<void> pack(File copy) {
    final path = copy.path;
    return Isolate.run(() async {
      _dropText(path);
      final packed = File('$path.gz');
      try {
        await File(path)
            .openRead()
            .transform(gzip.encoder)
            .pipe(packed.openWrite());
        File(path).deleteSync();
        packed.renameSync(path);
      } on Object {
        // Half of it (a full disk) would stay beside the library.
        try {
          if (packed.existsSync()) packed.deleteSync();
        } on FileSystemException {
          // The next backup writes over it.
        }
        rethrow;
      }
    });
  }

  /// Unpacks [packed] to [to].
  static Future<void> unpack(File packed, File to) {
    final (from, out) = (packed.path, to.path);
    return Isolate.run(
      () =>
          File(from)
              .openRead()
              .transform(gzip.decoder)
              .pipe(File(out).openWrite()),
    );
  }

  static void _dropText(String path) {
    final db = sqlite3.open(path);
    try {
      // Emptied together, and still there: a restored library opens as it
      // is, and reads the text of every score it has no note of.
      db.execute('BEGIN');
      SearchDb.emptyPageText.forEach(db.execute);
      db
        ..execute('COMMIT')
        ..execute('VACUUM');
    } on SqliteException catch (e) {
      // A damaged text index must not keep the library from being backed
      // up: it goes in as it is.
      debugPrint('Could not leave the page text out of the backup: $e');
      if (!db.autocommit) db.execute('ROLLBACK');
    } finally {
      db.close();
    }
  }
}
