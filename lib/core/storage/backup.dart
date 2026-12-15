import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';

import '../library/library.dart';
import 'app_storage.dart';
import 'backup_parts.dart';
import 'db/library_db.dart' show LibraryDb;

/// A local snapshot: when it was taken, why, and how many scores it holds.
typedef Snapshot = ({File file, DateTime taken, String reason, int scores});

/// What goes in a backup: files (path inside it → path on disk) and
/// files made for it (path inside it → bytes).
typedef _Contents = ({Map<String, String> files, Map<String, List<int>> made});

/// Backups (zips of the library folder) and the safety snapshots taken
/// before a restore or a sync (the same without PDFs, kept on the device,
/// newest [keepSnapshots], and beside those the newest [keepDaily] taken
/// once a day by `DailySnapshot`). Files are listed, zipped and unzipped in a
/// background isolate, so the app stays responsive meanwhile.
abstract final class Backups {
  static const keepSnapshots = 10;
  static const keepDaily = 7;

  /// The reasons of snapshots ([Snapshot.reason], part of their file name).
  static const daily = 'Daily';
  static const beforeSync = 'Before sync';
  static const beforeRestore = 'Before restore';

  /// The library's files that a backup holds: every document, the score
  /// PDFs when [full], and the [parts] asked for. `prefs.json` goes in
  /// whole, or cut down to the part asked for, or not at all.
  static Future<_Contents> _files({
    required bool full,
    Set<BackupPart> parts = const {...BackupPart.values},
    bool Function(String relative)? include,
  }) async {
    final root = AppStorage.root;
    if (root == null) throw StateError('Nothing is saved on this device');
    final listed = await _listIn(root.path, full: full);
    final files = <String, String>{};
    final made = <String, List<int>>{};
    for (final MapEntry(key: rel, value: file) in listed.entries) {
      if (BackupContents.deviceOnly.contains(rel)) continue;
      if (!(include?.call(rel) ?? true)) continue;
      if (rel == BackupContents.prefsFile) {
        if (parts.length == BackupPart.values.length) {
          files[rel] = file;
        } else if (parts.isNotEmpty) {
          final cut = BackupContents.prefsFor(
            await File(file).readAsBytes(),
            parts,
          );
          if (cut != null) made[rel] = cut;
        }
        continue;
      }
      final part = BackupContents.partOf(rel);
      if (part == null || parts.contains(part)) files[rel] = file;
    }
    return (files: files, made: made);
  }

  /// [_list] in a background isolate.
  static Future<Map<String, String>> _listIn(
    String root, {
    required bool full,
  }) => Isolate.run(() => _list(root, full: full));

  /// [_files] before the choices that need this isolate.
  static Map<String, String> _list(String root, {required bool full}) {
    final out = <String, String>{};
    for (final e in Directory(root).listSync(recursive: true)) {
      if (e is! File || e.path.endsWith('.tmp')) continue;
      // The database goes in as a copy taken at once ([_withLibrary]).
      if (e.uri.pathSegments.last.startsWith(LibraryDb.fileName)) continue;
      if (!full && e.path.toLowerCase().endsWith('.pdf')) continue;
      final rel = e.path
          .substring(root.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      out[rel] = e.path;
    }
    return out;
  }

  /// Runs [f] on a consistent copy of the library's database, taken now
  /// (the file itself may be mid-write), deleted after; null when the
  /// library isn't saved (as in tests).
  static Future<T> _withLibrary<T>(
    Future<T> Function(File? db) f, {
    String? copyName,
  }) async {
    // Named apart: a backup, a snapshot and a sync may each have one.
    final name =
        copyName ?? '$_copyPrefix${DateTime.now().microsecondsSinceEpoch}.db';
    final copy = File(
      '${AppStorage.root!.parent.path}${Platform.pathSeparator}$name',
    );
    if (!await Library.copySavedTo(copy)) return f(null);
    try {
      return await f(copy);
    } finally {
      if (copy.existsSync()) copy.deleteSync();
    }
  }

  static const _copyPrefix = 'library-backup-';

  /// Deletes copies left behind when the app was closed during a backup
  /// (at launch, before any is made).
  static void clearCopies() {
    final base = AppStorage.root?.parent;
    if (base == null) return;
    for (final e in base.listSync()) {
      if (e is! File) continue;
      if (!e.uri.pathSegments.last.startsWith(_copyPrefix)) continue;
      try {
        e.deleteSync();
      } on FileSystemException {
        // Left for the next launch.
      }
    }
  }

  /// Hands [use] what a full backup holds now (for a cloud backup, which
  /// uploads the files one by one): files by their path inside it, among
  /// them a copy of the library's database that lasts until [use] is
  /// done, and files made for it.
  static Future<T> withContents<T>(
    Future<T> Function(Map<String, String> files, Map<String, List<int>> made)
    use, {
    required bool settings,
    required bool bindings,
    bool Function(String relative)? include,
  }) async {
    await AppStorage.flush();
    final c = await _files(
      full: true,
      parts: _parts(settings: settings, bindings: bindings),
      include: include,
    );
    // The copy has a name of its own, which [clearCopies] leaves alone: the
    // background backup may be using it. Only one is made at a time.
    return _withLibrary((db) {
      if (db != null) c.files[LibraryDb.fileName] = db.path;
      return use(c.files, c.made);
    }, copyName: 'library-cloud.db');
  }

  /// Packs [files] (path inside it → path on disk) as a backup at [out]
  /// for [restoreFile]. It says it holds no PDFs, so the ones here stay.
  static Future<void> pack(
    File out,
    Map<String, String> files, {
    required bool settings,
    required bool bindings,
  }) => _zipTo(out.path, files, {
    'backup.json': _info(
      full: false,
      parts: _parts(settings: settings, bindings: bindings),
    ),
  });

  static List<int> _info({
    required bool full,
    Set<BackupPart> parts = const {...BackupPart.values},
  }) => utf8.encode(
    jsonEncode({
      'format': 'encorebackup',
      'version': 1,
      'full': full,
      ...BackupContents.toInfo(parts),
      'created': DateTime.now().toIso8601String(),
      'scores': Library.shared.scores.length,
    }),
  );

  static void _record(int bytes) => AppStorage.write('backup', {
    'last': DateTime.now().toIso8601String(),
    'bytes': bytes,
    'full': true,
  });

  /// The [BackupPart]s asked for by [settings] and [bindings].
  static Set<BackupPart> _parts({
    required bool settings,
    required bool bindings,
  }) => {if (settings) BackupPart.settings, if (bindings) BackupPart.bindings};

  /// Zips the library folder in memory: every document, the score PDFs
  /// when [full], the app settings when [settings], the pedal and MIDI
  /// bindings when [bindings]. [onProgress] gets 0–1. (A full backup is
  /// better written with [writeFull], which never holds it all in memory.)
  static Future<Uint8List> create({
    required bool full,
    bool settings = true,
    bool bindings = true,
    void Function(double)? onProgress,
    bool Function(String relative)? include,
    bool record = true,
  }) async {
    await AppStorage.flush();
    final parts = _parts(settings: settings, bindings: bindings);
    final c = await _files(full: full, parts: parts, include: include);
    final made = {...c.made, 'backup.json': _info(full: full, parts: parts)};
    final zip = await _withLibrary((db) async {
      if (db != null && (include?.call(LibraryDb.fileName) ?? true)) {
        c.files[LibraryDb.fileName] = db.path;
      }
      return _zipInMemory(c.files, made);
    });
    onProgress?.call(1);
    if (record && full) _record(zip.length);
    return zip;
  }

  /// [files] and [made] (path inside the zip → bytes, `backup.json`
  /// among them) zipped in a background isolate.
  static Future<Uint8List> _zipInMemory(
    Map<String, String> files,
    Map<String, List<int>> made,
  ) => Isolate.run(() => _zip(files, made));

  static Uint8List _zip(
    Map<String, String> files,
    Map<String, List<int>> made,
  ) {
    final a = Archive();
    for (final MapEntry(key: rel, value: path) in files.entries) {
      final bytes = File(path).readAsBytesSync();
      a.addFile(ArchiveFile(rel, bytes.length, bytes));
    }
    for (final MapEntry(key: rel, value: bytes) in made.entries) {
      a.addFile(ArchiveFile(rel, bytes.length, bytes));
    }
    return Uint8List.fromList(ZipEncoder().encode(a));
  }

  /// Writes [files] (path inside the zip → path on disk) and [made] (path
  /// inside it → bytes, `backup.json` among them) as a zip at [out],
  /// streaming them in a background isolate.
  static Future<void> _zipTo(
    String out,
    Map<String, String> files,
    Map<String, List<int>> made,
  ) => Isolate.run(() async {
    final zip = ZipFileEncoder()..create(out);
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
      for (final MapEntry(key: rel, value: bytes) in made.entries) {
        zip.addArchiveFile(ArchiveFile(rel, bytes.length, bytes));
      }
    } finally {
      await zip.close();
    }
  });

  /// Writes a full backup to [out], streaming it from the library's files
  /// in a background isolate, and returns its size. App settings go in
  /// when [settings], pedal and MIDI bindings when [bindings].
  static Future<int> writeFull(
    File out, {
    bool settings = true,
    bool bindings = true,
  }) async {
    await AppStorage.flush();
    final parts = _parts(settings: settings, bindings: bindings);
    final c = await _files(full: true, parts: parts);
    final made = {...c.made, 'backup.json': _info(full: true, parts: parts)};
    final partial = File('${out.path}.partial');
    try {
      await _withLibrary((db) async {
        if (db != null) c.files[LibraryDb.fileName] = db.path;
        await _zipTo(partial.path, c.files, made);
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

  /// The parts the backup file at [file] holds, from its `backup.json`.
  static Future<Set<BackupPart>> partsIn(File file) {
    final path = file.path;
    return Isolate.run(
      () => _open((bytes: null, path: path), (a) async {
        final info = a.findFile('backup.json');
        if (info == null) {
          throw const FormatException("That file isn't an Encore backup");
        }
        return BackupContents.fromInfo(
          jsonDecode(utf8.decode(info.content)) as Map,
        );
      }),
    );
  }

  /// Puts a backup's files back. Without [settings], this device's app
  /// settings are left as they are, and without [bindings] its pedal and
  /// MIDI bindings (and always when the backup doesn't hold them). This
  /// device's identity is never replaced. A backup without PDFs keeps the
  /// PDFs already here. Reload the library and preferences afterwards.
  static Future<void> restore(
    Uint8List zip, {
    bool settings = true,
    bool bindings = true,
    bool Function(String relative)? keep,
  }) => _restore(
    (bytes: zip, path: null),
    parts: _parts(settings: settings, bindings: bindings),
    keep: keep,
  );

  /// [restore] from the backup file at [file], read a part at a time.
  static Future<void> restoreFile(
    File file, {
    bool settings = true,
    bool bindings = true,
    bool Function(String relative)? keep,
  }) => _restore(
    (bytes: null, path: file.path),
    parts: _parts(settings: settings, bindings: bindings),
    keep: keep,
  );

  static Future<void> _restore(
    _Zip zip, {
    required Set<BackupPart> parts,
    bool Function(String relative)? keep,
  }) async {
    final root = AppStorage.root!;
    final rootPath = root.path;
    final found = await Isolate.run(() => _inspect(zip, rootPath));
    final full = found.info['full'] == true;
    // Only the parts asked for that the backup holds come back.
    final restoring = parts.intersection(BackupContents.fromInfo(found.info));
    final kept = {
      if (keep != null)
        for (final rel in [...found.here, ...found.names])
          if (keep(rel)) rel,
    };
    await AppStorage.flush();
    // Snapshot first, so a restore can be undone.
    await snapshot(beforeRestore);
    // The database file is replaced: closed while that happens, opened
    // again after (on what was restored, or on what's left on failure).
    await Library.close();
    AppStorage.closeDatabase();
    try {
      await Isolate.run(
        () => _putBack(zip, rootPath, full: full, parts: restoring, kept: kept),
      );
    } finally {
      AppStorage.discardPending();
      AppStorage.openDatabase();
      await Library.load();
    }
  }

  /// [zip] opened ([use] gets it), its input closed after.
  static Future<T> _open<T>(_Zip zip, Future<T> Function(Archive a) use) async {
    if (zip.bytes case final bytes?) {
      return use(ZipDecoder().decodeBytes(bytes));
    }
    final input = InputFileStream(zip.path!);
    try {
      return await use(ZipDecoder().decodeStream(input));
    } finally {
      await input.close();
    }
  }

  /// What [zip] says of itself (`backup.json`), its files, and the files
  /// in the library folder at [root] (paths inside it).
  static Future<
    ({Map<Object?, Object?> info, List<String> names, List<String> here})
  >
  _inspect(_Zip zip, String root) => _open(zip, (a) async {
    final info = a.findFile('backup.json');
    if (info == null) {
      throw const FormatException("That file isn't an Encore backup");
    }
    return (
      info: jsonDecode(utf8.decode(info.content)) as Map,
      names: [
        for (final f in a.files)
          if (f.isFile) f.name,
      ],
      here: [
        for (final e in Directory(root).listSync(recursive: true))
          if (e is File)
            e.path
                .substring(root.length + 1)
                .replaceAll(Platform.pathSeparator, '/'),
      ],
    );
  });

  static Future<void> _putBack(
    _Zip zip,
    String root, {
    required bool full,
    required Set<BackupPart> parts,
    required Set<String> kept,
  }) => _open(zip, (a) async {
    // Left as they are: this device's own files, and the parts not
    // restored. (prefs.json is put together below.)
    bool stays(String relative) {
      if (BackupContents.deviceOnly.contains(relative)) return true;
      if (relative == BackupContents.prefsFile) return true;
      final part = BackupContents.partOf(relative);
      return part != null && !parts.contains(part);
    }

    for (final e in Directory(root).listSync(recursive: true)) {
      if (e is! File) continue;
      final name = e.path.toLowerCase();
      final relative = e.path
          .substring(root.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (kept.contains(relative) || stays(relative)) continue;
      if (!full && name.endsWith('.pdf')) continue;
      e.deleteSync();
    }
    for (final f in a.files) {
      if (!f.isFile || kept.contains(f.name)) continue;
      if (f.name == BackupContents.prefsFile) {
        final here = File('$root/${f.name}');
        final merged = BackupContents.mergePrefs(
          here.existsSync() ? here.readAsBytesSync() : null,
          f.content,
          parts,
        );
        if (merged != null) here.writeAsBytesSync(merged);
        continue;
      }
      if (stays(f.name)) continue;
      final out = File('$root/${f.name}');
      await out.parent.create(recursive: true);
      final stream = OutputFileStream(out.path);
      try {
        f.writeContent(stream);
      } finally {
        await stream.close();
      }
    }
  });

  static Directory? get _snapshotDir {
    final root = AppStorage.root;
    return root == null
        ? null
        : Directory('${root.parent.path}${Platform.pathSeparator}snapshots');
  }

  /// Saves a metadata-only snapshot named for [reason], and drops the
  /// oldest beyond [keepSnapshots] (or [keepDaily]: neither kind pushes
  /// out the other). [include] picks the files that go in (all if null).
  static Future<void> snapshot(
    String reason, {
    bool Function(String relative)? include,
  }) async {
    final dir = _snapshotDir;
    if (dir == null) return;
    await dir.create(recursive: true);
    await AppStorage.flush();
    final c = await _files(full: false, include: include);
    final made = {...c.made, 'backup.json': _info(full: false)};
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final safe = reason.replaceAll(RegExp('[^A-Za-z0-9 ]'), '');
    final out =
        '${dir.path}${Platform.pathSeparator}${stamp}_${Library.shared.scores.length}_$safe.zip';
    await _withLibrary((db) async {
      if (db != null) c.files[LibraryDb.fileName] = db.path;
      await _zipTo(out, c.files, made);
    });
    final isDaily = reason == daily;
    final sameKind = (await snapshots()).where(
      (s) => (s.reason == daily) == isDaily,
    );
    for (final s in sameKind.skip(isDaily ? keepDaily : keepSnapshots)) {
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

/// A backup to read: in memory, or the file at [path].
typedef _Zip = ({Uint8List? bytes, String? path});
