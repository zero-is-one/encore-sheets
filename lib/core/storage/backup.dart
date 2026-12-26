import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';

import '../known_problem.dart';
import '../library/library.dart';
import 'app_storage.dart';
import 'backup_parts.dart';
import 'db/library_db.dart' show LibraryDb;
import 'library_arrival.dart';
import 'library_check.dart';
import 'library_lock.dart';
import 'library_replaced.dart';
import 'pdf_stamps.dart';
import 'restore_files.dart';

part 'backup_zip.dart';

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

  /// Closes what else in the app has the library's files open (the score
  /// windows, each with its database): they're about to be replaced.
  static Future<void> Function()? beforeReplacing;

  /// The reasons of snapshots ([Snapshot.reason], part of their file name).
  static const daily = 'Daily';
  static const beforeSync = 'Before sync';
  static const beforeRestore = 'Before restore';

  /// The library's files that a backup holds: every document, the score
  /// PDFs when [full], and the [parts] asked for. `prefs.json` goes in
  /// whole, or cut down to the part asked for and the shared layers.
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
        } else {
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
      // On its way in by a sync.
      if (e.path.endsWith('.sync')) continue;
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
    try {
      return await f(await Library.copySavedTo(copy) ? copy : null);
    } finally {
      try {
        // Also half a copy, when there was no room for all of it.
        if (copy.existsSync()) copy.deleteSync();
      } on FileSystemException {
        // Left for the next launch.
      }
    }
  }

  static const _copyPrefix = 'library-backup-';

  /// The backup file, beside the library folder, a recovery makes of a copy
  /// in a backup place.
  static const recoveryZip = 'recovery.zip';

  /// Deletes the [recoveryZip], once it has been used.
  static void clearRecoveryZip() {
    final base = AppStorage.root?.parent;
    if (base == null) return;
    for (final e in base.listSync()) {
      final name = e.path.split(Platform.pathSeparator).last;
      if (!name.startsWith(recoveryZip)) continue;
      try {
        e.deleteSync(recursive: true);
      } on FileSystemException {
        // Left for the next launch.
      }
    }
  }

  /// Ends the name of a zip still being written.
  static const _partial = '.partial';

  /// Deletes copies and half-written snapshots left behind when the app was
  /// closed during a backup (at launch, before any is made).
  static void clearCopies() {
    clearRecoveryZip();
    final base = AppStorage.root?.parent;
    final dir = _snapshotDir;
    if (base == null || dir == null) return;
    for (final e in [
      ...base.listSync(),
      if (dir.existsSync()) ...dir.listSync(),
    ]) {
      if (e is! File) continue;
      final name = e.uri.pathSegments.last;
      final half = e.parent.path == dir.path && name.endsWith(_partial);
      if (!half && !name.startsWith(_copyPrefix)) continue;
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
  /// done, and files made for it. [onRead] is called just before they're
  /// read: a later change may not be in them, and by the stamps a PDF that
  /// was replaced since can be told.
  static Future<T> withContents<T>(
    Future<T> Function(
      Map<String, String> files,
      Map<String, List<int>> made,
      PdfStamps stamps,
    )
    use, {
    required bool settings,
    required bool bindings,
    bool Function(String relative)? include,
    void Function()? onRead,
  }) async {
    final stamps = await PdfStamps.take();
    await AppStorage.flush();
    onRead?.call();
    final c = await _files(
      full: true,
      parts: _parts(settings: settings, bindings: bindings),
      include: include,
    );
    // The copy has a name of its own, which [clearCopies] leaves alone: the
    // background backup may be using it. Only one is made at a time.
    return _withLibrary((db) {
      if (db != null) c.files[LibraryDb.fileName] = db.path;
      return use(c.files, c.made, stamps);
    }, copyName: 'library-cloud.db');
  }

  /// Packs [files] (path inside it → path on disk) as a backup at [out]
  /// for [restoreFile]. It says it holds no PDFs, so the ones here stay;
  /// which recordings do is up to [restoreFile]'s `keep`.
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

  /// [audio]: whether the recordings and tracks weren't left out.
  static List<int> _info({
    required bool full,
    bool audio = true,
    Set<BackupPart> parts = const {...BackupPart.values},
  }) => utf8.encode(
    jsonEncode({
      'format': 'encorebackup',
      'version': 1,
      'full': full,
      'audio': audio,
      ...BackupContents.toInfo(parts),
      'created': DateTime.now().toIso8601String(),
      'scores': Library.shared.scores.length,
    }),
  );

  /// A file name for a backup made at [t]: "Encore backup 2026-12-07
  /// 21.04.zip".
  static String fileName(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    final day = '${t.year}-${two(t.month)}-${two(t.day)}';
    return 'Encore backup $day ${two(t.hour)}.${two(t.minute)}.zip';
  }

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
  /// streaming them in a background isolate. It gets its name only once
  /// it's whole and [stamps] still hold; a failure leaves nothing.
  static Future<void> _zipTo(
    String out,
    Map<String, String> files,
    Map<String, List<int>> made, {
    PdfStamps? stamps,
  }) async {
    final partial = File('$out$_partial');
    try {
      await _stream(partial.path, files, made);
      await stamps?.checkAll();
      final old = File(out);
      if (old.existsSync()) old.deleteSync();
      await partial.rename(out);
    } on Object {
      if (partial.existsSync()) partial.deleteSync();
      rethrow;
    }
  }

  static Future<void> _stream(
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
  /// when [settings], pedal and MIDI bindings when [bindings], recordings
  /// and practice tracks when [audio]. It starts again when a PDF is
  /// replaced meanwhile: its marks would be those of the one before.
  static Future<int> writeFull(
    File out, {
    bool settings = true,
    bool bindings = true,
    bool audio = true,
  }) async {
    final parts = _parts(settings: settings, bindings: bindings);
    for (var again = 2; ; again--) {
      final stamps = await PdfStamps.take();
      try {
        await _writeFull(out, parts, stamps, audio: audio);
        return await out.length();
      } on LibraryChanged {
        if (again == 0) rethrow;
      }
    }
  }

  static Future<void> _writeFull(
    File out,
    Set<BackupPart> parts,
    PdfStamps stamps, {
    required bool audio,
  }) async {
    await AppStorage.flush();
    final c = await _files(
      full: true,
      parts: parts,
      include: (p) => audio || !BackupContents.isAudio(p),
    );
    final made = {
      ...c.made,
      'backup.json': _info(full: true, audio: audio, parts: parts),
    };
    await _withLibrary((db) async {
      if (db != null) c.files[LibraryDb.fileName] = db.path;
      await _zipTo(out.path, c.files, made, stamps: stamps);
    });
  }

  /// What the backup file at [file] holds, from its `backup.json`: its
  /// parts, its scores and when it was made (null when it doesn't say).
  static Future<({Set<BackupPart> parts, int? scores, DateTime? made})> infoOf(
    File file,
  ) {
    final path = file.path;
    return Isolate.run(
      () => _BackupZip.open((bytes: null, path: path), (a) async {
        final info = a.findFile('backup.json');
        if (info == null) {
          throw const FormatException("That file isn't an Encore backup");
        }
        final j = jsonDecode(utf8.decode(info.content)) as Map;
        return (
          parts: BackupContents.fromInfo(j),
          scores: j['scores'] as int?,
          made: DateTime.tryParse(j['created'] as String? ?? ''),
        );
      }),
    );
  }

  /// Puts a backup's files back. Without [settings], this device's app
  /// settings are left as they are, and without [bindings] its pedal and
  /// MIDI bindings (and always when the backup doesn't hold them). This
  /// device's identity is never replaced. A backup without PDFs keeps the
  /// PDFs already here, and one without recordings the recordings. Reload the
  /// library and preferences afterwards.
  static Future<void> restore(
    Uint8List zip, {
    bool settings = true,
    bool bindings = true,
    bool Function(String relative)? keep,
  }) => LibraryLock.run(
    () => _restore(
      (bytes: zip, path: null),
      parts: _parts(settings: settings, bindings: bindings),
      keep: keep,
    ),
  );

  /// [restore] from the backup file at [file], read a part at a time.
  /// [replacing] is called before the copy to undo it with is made.
  /// [replaced] is called as soon as its files are in place, before
  /// anything else could save what's in memory over them.
  static Future<void> restoreFile(
    File file, {
    bool settings = true,
    bool bindings = true,
    bool Function(String relative)? keep,
    void Function()? replacing,
    void Function()? replaced,
  }) => LibraryLock.run(
    () => _restore(
      (bytes: null, path: file.path),
      parts: _parts(settings: settings, bindings: bindings),
      keep: keep,
      replacing: replacing,
      replaced: replaced,
    ),
  );

  static Future<void> _restore(
    _Zip zip, {
    required Set<BackupPart> parts,
    bool Function(String relative)? keep,
    void Function()? replacing,
    void Function()? replaced,
  }) async {
    final root = AppStorage.root!;
    final rootPath = root.path;
    final found = await Isolate.run(() => _BackupZip.inspect(zip, rootPath));
    final full = found.info['full'] == true;
    // Only the parts asked for that the backup holds come back.
    final restoring = parts.intersection(BackupContents.fromInfo(found.info));
    final audio = BackupContents.holdsAudio(found.info, found.names);
    final kept = {
      for (final rel in [...found.here, ...found.names])
        if ((keep?.call(rel) ?? false) ||
            // A safety copy holds only the recordings that were about to go.
            (!audio &&
                BackupContents.isAudio(rel) &&
                !found.names.contains(rel)))
          rel,
    };
    // First: a score window hands over what's typed in it as it closes, and
    // the snapshot has to have that.
    await beforeReplacing?.call();
    replacing?.call();
    await AppStorage.flush();
    // Snapshot first, so a restore can be undone.
    final going = await Isolate.run(
      () => _BackupZip.recordingsGoing(zip, rootPath, kept),
    );
    await snapshot(beforeRestore, include: BackupContents.light(going));
    // The database file is replaced: closed while that happens, opened
    // again after (on what was restored, or on what's left on failure).
    Library.filesReplacing?.call();
    await Library.close();
    AppStorage.closeDatabase();
    var done = false;
    try {
      await Isolate.run(
        () => _BackupZip.putBack(
          zip,
          rootPath,
          full: full,
          parts: restoring,
          kept: kept,
        ),
      );
      done = true;
    } finally {
      AppStorage.discardPending();
      AppStorage.openDatabase();
      try {
        if (done) replaced?.call();
      } finally {
        await Library.load();
      }
    }
    // The library that came was checked, and has opened.
    LibraryCheck.suspect = false;
  }

  static Directory? get _snapshotDir {
    final root = AppStorage.root;
    return root == null
        ? null
        : Directory('${root.parent.path}${Platform.pathSeparator}snapshots');
  }

  /// Saves a metadata-only snapshot named for [reason], and drops the
  /// oldest beyond [keepSnapshots] (or [keepDaily]: neither kind pushes
  /// out the other). [include] picks the files that go in (all if null;
  /// [BackupContents.light] keeps it small). [inUse], the one being merged,
  /// stays.
  static Future<void> snapshot(
    String reason, {
    bool Function(String relative)? include,
    File? inUse,
  }) async {
    final dir = _snapshotDir;
    if (dir == null) return;
    await dir.create(recursive: true);
    await AppStorage.flush();
    final c = await _files(full: false, include: include);
    final audio = include?.call('audio/track.m4a') ?? true;
    final made = {...c.made, 'backup.json': _info(full: false, audio: audio)};
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final safe = reason.replaceAll(RegExp('[^A-Za-z0-9 ]'), '');
    final out =
        '${dir.path}${Platform.pathSeparator}${stamp}_${Library.shared.scores.length}_$safe.zip';
    await _withLibrary((db) async {
      // One without its library would only push out a good one.
      if (db == null) throw StateError('The library is closed');
      c.files[LibraryDb.fileName] = db.path;
      await _zipTo(out, c.files, made);
    });
    final isDaily = reason == daily;
    // This one stays whatever the dates of the others: the clock may have
    // been ahead.
    final others = (await snapshots()).where(
      (s) => (s.reason == daily) == isDaily && s.file.path != out,
    );
    for (final s in others.skip((isDaily ? keepDaily : keepSnapshots) - 1)) {
      if (s.file.path == inUse?.path) continue;
      try {
        s.file.deleteSync();
      } on FileSystemException {
        // Open somewhere: it goes after the next one.
      }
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
