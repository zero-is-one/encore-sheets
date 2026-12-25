import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive_io.dart';
import 'package:sqlite3/sqlite3.dart';

import '../known_problem.dart';
import 'backup_parts.dart';
import 'db/library_db.dart' show LibraryDb;
import 'library_arrival.dart';
import 'recovery_plan.dart';
import 'restore_files.dart';

/// The files of a recovery (`LibraryRecovery`): reading them, and putting
/// the recovered library in place. Runs in background isolates.
abstract final class RecoveryFiles {
  /// What can still be read of the scores (the Trash's included) in the
  /// database at [path], by id: from the first on until the damage, then
  /// from the last back.
  static Map<int, KnownScore> salvage(String path) {
    final out = <int, KnownScore>{};
    if (!File(path).existsSync()) return out;
    Database? db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly);
      for (final order in ['ASC', 'DESC']) {
        try {
          final rows = db.prepare(
            'SELECT id, uid, title, composer, pages, added_at, file, parent '
            'FROM scores ORDER BY id $order',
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
                final String? added,
                final String? file,
                final String parent,
              ]) {
                out[id] = (
                  id: id,
                  uid: uid,
                  title: title,
                  composer: composer,
                  pages: pages < 1 ? 1 : pages,
                  added: added,
                  // A piece shows its book's.
                  file: file ?? (parent.isEmpty ? 'scores/$id.pdf' : null),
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
      final a = ZipDecoder().decodeStream(input, verify: true);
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

  /// The files the backup [zip] would put in [root]: those there just so
  /// already ([same]), and the PDFs among the others ([incoming]). [used]
  /// is the highest score id either has used, [audio] the files of the
  /// audio library ([audioIn]) the library then has.
  static Future<
    ({Set<String> same, Set<String> incoming, int used, Set<String> audio})
  >
  compare(String zip, String root) async {
    final same = <String>{};
    final incoming = <String>{};
    final ids = File('$root/$_ids');
    var used = ids.existsSync() ? _erasedIn(ids.readAsBytesSync()) : 0;
    Set<String>? audio;
    final input = InputFileStream(zip);
    try {
      for (final f in ZipDecoder().decodeStream(input, verify: true).files) {
        final rel = f.name.replaceAll(r'\', '/');
        if (!f.isFile || !BackupContents.isInside(rel)) continue;
        if (rel == _ids) used = math.max(used, _erasedIn(f.content));
        if (rel == _audio) audio = _audioFiles(f.content);
        final here = File('$root/$rel');
        if (here.existsSync() &&
            here.lengthSync() == f.size &&
            getCrc32(here.readAsBytesSync()) == f.crc32) {
          same.add(rel);
        } else if (RecoveryPlan.idOf(rel) != null) {
          incoming.add(rel);
        }
      }
    } finally {
      await input.close();
    }
    return (
      same: same,
      incoming: incoming,
      used: used,
      audio: audio ?? audioIn(root),
    );
  }

  /// The list of the audio library (`AudioLibrary`).
  static const _audio = 'audio/library.json';

  /// The files the audio library in [root] lists.
  static Set<String> audioIn(String root) {
    final list = File('$root/$_audio');
    return list.existsSync() ? _audioFiles(list.readAsBytesSync()) : const {};
  }

  static Set<String> _audioFiles(List<int> json) {
    try {
      final j = jsonDecode(utf8.decode(json)) as Map;
      return {
        for (final a in j['items'] as List)
          if (a case {'file': final String f}) f,
      };
    } on Object {
      return const {};
    }
  }

  /// The highest id an erased score had, or an import held
  /// (`LibraryTrash`).
  static const _ids = 'score_ids.json';

  static int _erasedIn(List<int> json) {
    try {
      final j = jsonDecode(utf8.decode(json)) as Map;
      return math.max(j['erased'] as int? ?? 0, j['ahead'] as int? ?? 0);
    } on Object {
      return 0;
    }
  }

  /// Puts the database [fresh] in the library folder [root], with the other
  /// files of the backup [zip] (null: none), but for those in [same], and
  /// the mark [arrival]; [out] makes room. All of it is unpacked beside the
  /// library first, and what it replaces is kept ([LibraryArrival.aside]):
  /// when it fails, or the app is closed part-way, everything is as it was,
  /// or in place.
  static Future<void> putIn(
    String root, {
    required String fresh,
    required String? zip,
    required LibraryArrival arrival,
    Set<String> same = const {},
    List<String> out = const [],
  }) async {
    final swap = RestoreFiles(root)..begin();
    final staging = swap.staging.path;
    try {
      File(fresh).renameSync('$staging/${LibraryDb.fileName}');
      arrival.write(staging);
      final others = zip == null
          ? const <String>[]
          : await _unpackOthers(zip, root, staging, same);
      swap.swap(
        old: [
          for (final end in ['', '-wal', '-shm']) '${LibraryDb.fileName}$end',
          ...out,
        ],
        incoming: [LibraryDb.fileName, LibraryArrival.fileName, ...others],
      );
    } finally {
      swap.end();
    }
  }

  /// Unpacks the other files of the backup [zip] in [staging], but for this
  /// device's own and its settings (the shared layers aside), and those in
  /// [root] already ([same]). Returns their names.
  static Future<List<String>> _unpackOthers(
    String zip,
    String root,
    String staging,
    Set<String> same,
  ) async {
    final out = <String>[];
    final input = InputFileStream(zip);
    try {
      for (final f in ZipDecoder().decodeStream(input, verify: true).files) {
        final rel = f.name.replaceAll(r'\', '/');
        if (!f.isFile || rel == LibraryDb.fileName) continue;
        if (!BackupContents.isInside(rel)) continue;
        if (BackupContents.deviceOnly.contains(rel)) continue;
        // The PDFs it lists for deleting may be other scores' here.
        if (rel == 'files_to_erase.json' || same.contains(rel)) continue;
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
