import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:sqlite3/sqlite3.dart';

import '../known_problem.dart';
import 'backup_parts.dart';
import 'db/library_db.dart' show LibraryDb;
import 'library_arrival.dart';
import 'restore_files.dart';

/// What a library's database says about a score.
typedef KnownScore = ({String uid, String title, String composer, int pages});

/// The files of a recovery (`LibraryRecovery`): reading them, and putting
/// the recovered library in place. Runs in background isolates.
abstract final class RecoveryFiles {
  /// What can still be read of the scores in the damaged database at
  /// [path]: from the first on until the damage, then from the last back.
  static Map<int, KnownScore> salvage(String path) {
    final out = <int, KnownScore>{};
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
  static Future<void> unpackDb(String zip, String to) async {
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

  /// Puts the database [fresh] in the library folder [root], with the other
  /// files of the backup [zip] (null: none) and the mark [arrival]. All of
  /// it is unpacked beside the library first, and what it replaces is kept
  /// ([LibraryArrival.aside]): when it fails, or the app is closed part-way,
  /// everything is as it was, or in place.
  static Future<void> putIn(
    String root, {
    required String fresh,
    required String? zip,
    required LibraryArrival arrival,
  }) async {
    final swap = RestoreFiles(root)..begin();
    final staging = swap.staging.path;
    try {
      File(fresh).renameSync('$staging/${LibraryDb.fileName}');
      arrival.write(staging);
      final others = zip == null
          ? const <String>[]
          : await _unpackOthers(zip, root, staging);
      swap.swap(
        old: [
          for (final end in ['', '-wal', '-shm']) '${LibraryDb.fileName}$end',
        ],
        incoming: [LibraryDb.fileName, LibraryArrival.fileName, ...others],
      );
    } finally {
      swap.end();
    }
  }

  /// Unpacks the other files of the backup [zip] in [staging], but for this
  /// device's own and its settings (the shared layers aside), and those in
  /// [root] already. Returns their names.
  static Future<List<String>> _unpackOthers(
    String zip,
    String root,
    String staging,
  ) async {
    final out = <String>[];
    final input = InputFileStream(zip);
    try {
      for (final f in ZipDecoder().decodeStream(input).files) {
        final rel = f.name.replaceAll(r'\', '/');
        if (!f.isFile || rel == LibraryDb.fileName) continue;
        if (!BackupContents.isInside(rel)) continue;
        if (BackupContents.deviceOnly.contains(rel)) continue;
        final here = File('$root/$rel');
        final to = File('$staging/$rel')..parent.createSync(recursive: true);
        if (here.existsSync()) {
          if (rel == BackupContents.prefsFile) {
            // The shared layers go with the ink being restored.
            final merged = BackupContents.mergePrefs(
              here.readAsBytesSync(),
              f.content,
              const {},
            );
            if (merged == null) continue;
            to.writeAsBytesSync(merged, flush: true);
            out.add(rel);
            continue;
          }
          if (BackupContents.partOf(rel) != null) continue;
          if (here.lengthSync() == f.size &&
              getCrc32(here.readAsBytesSync()) == f.crc32) {
            continue;
          }
        }
        _write(f, to.path);
        out.add(rel);
      }
    } finally {
      await input.close();
    }
    return out;
  }

  static void _write(ArchiveFile f, String to) {
    final out = OutputFileStream(to);
    try {
      f.writeContent(out);
    } finally {
      out.closeSync();
    }
    if (File(to).lengthSync() != f.size) {
      throw FormatException('Damaged backup: ${f.name}');
    }
  }
}
