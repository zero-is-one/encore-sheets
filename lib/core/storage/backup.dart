import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';

import '../library/library.dart';
import 'app_storage.dart';
import 'db/library_db.dart' show LibraryDb;

/// A local snapshot: when it was taken, why, and how many scores it holds.
typedef Snapshot = ({File file, DateTime taken, String reason, int scores});

/// Backups (zips of the library folder) and the safety snapshots taken
/// before a restore or a sync (the same without PDFs, kept on the device,
/// newest [keepSnapshots]).
abstract final class Backups {
  static const keepSnapshots = 10;

  /// The library's files (by path inside it) that a backup holds: every
  /// document, the score PDFs when [full], prefs.json when [settings].
  static Map<String, File> _files({
    required bool full,
    bool settings = true,
    bool Function(String relative)? include,
  }) {
    final root = AppStorage.root;
    if (root == null) throw StateError('Nothing is saved on this device');
    final out = <String, File>{};
    for (final e in root.listSync(recursive: true)) {
      if (e is! File || e.path.endsWith('.tmp')) continue;
      // The database goes in as a copy taken at once ([_withLibrary]).
      if (e.uri.pathSegments.last.startsWith(LibraryDb.fileName)) continue;
      if (!full && e.path.toLowerCase().endsWith('.pdf')) continue;
      final rel = e.path
          .substring(root.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (!settings && rel == 'prefs.json') continue;
      if (include != null && !include(rel)) continue;
      out[rel] = e;
    }
    return out;
  }

  /// Runs [f] on a consistent copy of the library's database, taken now
  /// (the file itself may be mid-write), deleted after; null when the
  /// library isn't saved (as in tests).
  static Future<T> _withLibrary<T>(Future<T> Function(File? db) f) async {
    final copy = File(
      '${AppStorage.root!.parent.path}${Platform.pathSeparator}'
      'library-backup.db',
    );
    if (!await Library.copySavedTo(copy)) return f(null);
    try {
      return await f(copy);
    } finally {
      if (copy.existsSync()) copy.deleteSync();
    }
  }

  static List<int> _info({required bool full, required bool settings}) =>
      utf8.encode(
        jsonEncode({
          'format': 'encorebackup',
          'version': 1,
          'full': full,
          'settings': settings,
          'created': DateTime.now().toIso8601String(),
          'scores': Library.shared.scores.length,
        }),
      );

  static void _record(int bytes) => AppStorage.write('backup', {
    'last': DateTime.now().toIso8601String(),
    'bytes': bytes,
    'full': true,
  });

  /// Zips the library folder in memory: every document, and the score
  /// PDFs when [full]. [onProgress] gets 0–1. (A full backup is better
  /// written with [writeFull], which never holds it all in memory.)
  static Future<Uint8List> create({
    required bool full,
    bool settings = true,
    void Function(double)? onProgress,
    bool Function(String relative)? include,
    bool record = true,
  }) async {
    await AppStorage.flush();
    final files = _files(full: full, settings: settings, include: include);
    final a = Archive();
    for (final (i, MapEntry(key: rel, value: f)) in files.entries.indexed) {
      final bytes = await f.readAsBytes();
      a.addFile(ArchiveFile(rel, bytes.length, bytes));
      onProgress?.call((i + 1) / files.length);
    }
    if (include?.call(LibraryDb.fileName) ?? true) {
      final bytes = await _withLibrary((db) async => db?.readAsBytes());
      if (bytes != null) {
        a.addFile(ArchiveFile(LibraryDb.fileName, bytes.length, bytes));
      }
    }
    final info = _info(full: full, settings: settings);
    a.addFile(ArchiveFile('backup.json', info.length, info));
    final zip = Uint8List.fromList(ZipEncoder().encode(a));
    if (record && full) _record(zip.length);
    return zip;
  }

  /// Writes a full backup to [out], streaming it from the library's files
  /// in a background isolate, and returns its size. App settings go in
  /// when [settings].
  static Future<int> writeFull(File out, {bool settings = true}) async {
    await AppStorage.flush();
    final files = {
      for (final e in _files(full: true, settings: settings).entries)
        e.key: e.value.path,
    };
    final info = _info(full: true, settings: settings);
    final partial = File('${out.path}.partial');
    try {
      await _withLibrary((db) async {
        if (db != null) files[LibraryDb.fileName] = db.path;
        await Isolate.run(() async {
          final zip = ZipFileEncoder()..create(partial.path);
          try {
            for (final e in files.entries) {
              // PDFs and recordings are compressed already: store them.
              final name = e.key.toLowerCase();
              final packed = name.endsWith('.pdf') || name.endsWith('.m4a');
              await zip.addFile(
                File(e.value),
                e.key,
                packed ? ZipFileEncoder.store : null,
              );
            }
            zip.addArchiveFile(ArchiveFile('backup.json', info.length, info));
          } finally {
            await zip.close();
          }
        });
      });
    } on Object {
      if (partial.existsSync()) partial.deleteSync();
      rethrow;
    }
    if (out.existsSync()) out.deleteSync();
    final done = await partial.rename(out.path);
    final bytes = await done.length();
    _record(bytes);
    return bytes;
  }

  /// When the last backup was made and how big it was.
  static ({DateTime at, int bytes, bool full})? get last {
    final j = AppStorage.read('backup');
    final at = DateTime.tryParse(j?['last'] as String? ?? '');
    if (j == null || at == null) return null;
    return (at: at, bytes: j['bytes'] as int? ?? 0, full: j['full'] == true);
  }

  /// Puts a backup's files back. Without [settings], `prefs.json` is left
  /// as it is (and always when the backup has no settings). A backup
  /// without PDFs keeps the PDFs already here. Reload the library and
  /// preferences afterwards.
  static Future<void> restore(
    Uint8List zip, {
    bool settings = true,
    bool Function(String relative)? keep,
  }) => _restore(ZipDecoder().decodeBytes(zip), settings: settings, keep: keep);

  /// [restore] from the backup file at [file], read a part at a time.
  static Future<void> restoreFile(File file, {bool settings = true}) async {
    final input = InputFileStream(file.path);
    try {
      await _restore(ZipDecoder().decodeStream(input), settings: settings);
    } finally {
      await input.close();
    }
  }

  static Future<void> _restore(
    Archive a, {
    required bool settings,
    bool Function(String relative)? keep,
  }) async {
    final info = a.findFile('backup.json');
    if (info == null) {
      throw const FormatException("That file isn't an Encore backup");
    }
    final j = jsonDecode(utf8.decode(info.content)) as Map;
    final full = j['full'] == true;
    // A backup made without app settings leaves this device's alone.
    // (Older backups always held them.)
    final prefs = settings && j['settings'] != false;
    await AppStorage.flush();
    final root = AppStorage.root!;
    // Snapshot first, so a restore can be undone.
    await snapshot('Before restore');
    // The database file is replaced: closed while that happens, opened
    // again after (on what was restored, or on what's left on failure).
    await Library.close();
    AppStorage.closeDatabase();
    try {
      await _putBack(a, root, full: full, prefs: prefs, keep: keep);
    } finally {
      AppStorage.discardPending();
      AppStorage.openDatabase();
      await Library.load();
    }
  }

  static Future<void> _putBack(
    Archive a,
    Directory root, {
    required bool full,
    required bool prefs,
    bool Function(String relative)? keep,
  }) async {
    for (final e in root.listSync(recursive: true)) {
      if (e is! File) continue;
      final name = e.path.toLowerCase();
      final relative = e.path
          .substring(root.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (keep?.call(relative) ?? false) continue;
      if (!full && name.endsWith('.pdf')) continue;
      if (!prefs && name.endsWith('${Platform.pathSeparator}prefs.json')) {
        continue;
      }
      e.deleteSync();
    }
    for (final f in a.files) {
      if (!f.isFile || f.name == 'backup.json') continue;
      if (!prefs && f.name == 'prefs.json') continue;
      if (keep?.call(f.name) ?? false) continue;
      final out = AppStorage.file(f.name);
      await out.parent.create(recursive: true);
      final stream = OutputFileStream(out.path);
      try {
        f.writeContent(stream);
      } finally {
        await stream.close();
      }
    }
  }

  static Directory? get _snapshotDir {
    final root = AppStorage.root;
    return root == null
        ? null
        : Directory('${root.parent.path}${Platform.pathSeparator}snapshots');
  }

  /// Saves a metadata-only snapshot named for [reason], and drops the
  /// oldest beyond [keepSnapshots].
  static Future<void> snapshot(String reason) async {
    final dir = _snapshotDir;
    if (dir == null) return;
    await dir.create(recursive: true);
    final zip = await create(full: false, record: false);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final safe = reason.replaceAll(RegExp('[^A-Za-z0-9 ]'), '');
    await File(
      '${dir.path}${Platform.pathSeparator}${stamp}_${Library.shared.scores.length}_$safe.zip',
    ).writeAsBytes(zip);
    final all = await snapshots();
    for (final s in all.skip(keepSnapshots)) {
      s.file.deleteSync();
    }
  }

  /// Local snapshots, newest first.
  static Future<List<Snapshot>> snapshots() async {
    final dir = _snapshotDir;
    if (dir == null || !dir.existsSync()) return const [];
    final out = <Snapshot>[];
    for (final e in dir.listSync()) {
      if (e is! File || !e.path.endsWith('.zip')) continue;
      final name = e.uri.pathSegments.last.replaceAll('.zip', '');
      final parts = name.split('_');
      final ms = int.tryParse(parts.first);
      if (ms == null) continue;
      out.add((
        file: e,
        taken: DateTime.fromMillisecondsSinceEpoch(ms),
        scores: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
        reason: parts.length > 2 ? parts.sublist(2).join('_') : 'Snapshot',
      ));
    }
    out.sort((a, b) => b.taken.compareTo(a.taken));
    return out;
  }
}
