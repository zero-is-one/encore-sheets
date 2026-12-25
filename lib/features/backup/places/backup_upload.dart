import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/device_id.dart';
import '../../../core/device_name.dart';
import '../../../core/error_log.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/library_check.dart';
import '../../../core/storage/library_recovery.dart' show DamagedCopy;
import '../../../core/storage/library_replaced.dart';
import '../../../core/storage/pdf_stamps.dart';
import '../../sync/cloud/sync_drive.dart';
import '../../sync/local/fingerprints.dart';
import 'backup_folder.dart';
import 'backup_lock.dart';
import 'backup_place.dart';
import 'folder_drive.dart';
import 'library_pack.dart';
import 'restore_swap.dart';

export '../../../core/storage/pdf_stamps.dart' show LibraryChanged;

/// What a save came to: the library as it is in the place now, how many
/// files belonged in it but couldn't be read, and how many bytes went up.
typedef SavedCopy = ({BackupCopy copy, int skipped, int sent});

/// Throws a [FileSystemException] when [f] can't be read.
Future<void> _tryReading(File f) async {
  final open = await f.open();
  try {
    await open.read(1);
  } finally {
    await open.close();
  }
}

/// Throws a [DamagedCopy] when the library's database is damaged, and has it
/// looked at at the next launch. (The database itself: a copy made of it can
/// be sound, and merely lack what couldn't be read.)
Future<void> _checkLibrary() async {
  final problem = await LibraryCheck.problemIn(
    AppStorage.file(LibraryDb.fileName),
  );
  if (problem == null) return;
  LibraryCheck.suspect = true;
  final damaged = DamagedCopy(problem);
  ErrorLog.record('checking the library to back it up', damaged);
  throw damaged;
}

/// What never goes in: pictures made again from the PDFs, and sync's notes
/// on this device's files.
bool _leftOut(String path) =>
    path.startsWith('thumbs/') || path == 'sync_files.json';

/// Whether [path] is a recording or practice track.
bool isAudioFile(String path) => BackupContents.isAudio(path);

/// The files at [paths], gone from this device or unreadable just now, as
/// this library's newest copy in [folder] has them.
Future<List<BackupFile>> _lastKnown(
  BackupFolder folder,
  Set<String> paths,
) async {
  final last = await folder.latest(DeviceId.current);
  // Another library may have had other music under the same name.
  if (last == null ||
      LibraryReplaced.isOther(last.made, LibraryReplaced.dates.lastOrNull)) {
    return const [];
  }
  return [
    for (final f in last.files)
      if (paths.contains(f.path) && folder.has(f)) f,
  ];
}

/// Brings [folder] up to date with the library, holding what [place] asks
/// for: puts in the files it lacks, then the copy naming them, and clears
/// the copy before it unless that stays as a checkpoint. Nothing is written
/// when nothing changed. With [keep], a copy that stays until the user
/// deletes it is made too, dated so. Null when [stopped] part way.
/// [beforeFile] is waited for before each file goes up, and stops it all by
/// throwing. What the places [sharing] the folder keep stays too. [onProgress] gets the bytes done and to do; [onRead] is called once
/// what goes in has been decided: a later change isn't in it.
///
/// A file that can't be read is left out and counted, rather than keeping
/// everything else from being backed up. So is a PDF that's gone. The one in
/// the place stays in the backup either way. The library itself isn't: without
/// it there's no backup. Throws a [LibraryChanged] when a file changed or
/// went before it was in.
Future<SavedCopy?> uploadBackup({
  required BackupFolder folder,
  required BackupLock lock,
  required BackupPlace place,
  List<BackupPlace> sharing = const [],
  required bool Function() stopped,
  required void Function(int done, int total) onProgress,
  required void Function() onRead,
  Future<void> Function()? beforeFile,
  DateTime? keep,
}) {
  final settings = place.settings;
  final bindings = place.bindings;
  final audio = place.audio;
  final others = [
    for (final p in sharing)
      (every: p.spacing, keep: p.checkpoints, undo: p.undo),
  ];
  final prints = Fingerprints.load();
  var scores = 0;
  var setlists = 0;
  var pdfs = <String>{};
  return Backups.withContents(
    settings: settings,
    bindings: bindings,
    include: (p) => !_leftOut(p) && (audio || !isAudioFile(p)),
    onRead: () {
      scores = Library.shared.scores.length;
      setlists = Library.shared.setlists.length;
      pdfs = {
        for (final f in RestoreSwap.owners().keys)
          if (!f.startsWith('asset:')) f,
      };
      onRead();
    },
    (onDisk, made, pdfsBefore) async {
      if (onDisk.remove(LibraryDb.fileName) case final db?) {
        await _checkLibrary();
        await LibraryPack.pack(File(db));
        onDisk[LibraryPack.path] = db;
        lock.touch();
      }
      // Documents can be saved again while the PDFs upload: what goes
      // up is what they are now.
      final inMemory = <String, Uint8List>{
        for (final e in made.entries) e.key: Uint8List.fromList(e.value),
      };
      final files = <BackupFile>[
        for (final e in inMemory.entries)
          (path: e.key, hash: hashBytes(e.value), size: e.value.length),
      ];
      final source = <String, File>{};
      final stamps = <String, (int, DateTime)>{};
      final unread = <String>{};
      var skipped = 0;
      for (final MapEntry(key: path, value: at) in onDisk.entries) {
        if (stopped()) return null;
        final f = File(at);
        try {
          if (path.endsWith('.json')) {
            final bytes = await f.readAsBytes();
            inMemory[path] = bytes;
            files.add((path: path, hash: hashBytes(bytes), size: bytes.length));
            continue;
          }
          final stat = f.statSync();
          // (One that's gone isn't one that changed.)
          if (stat.type != FileSystemEntityType.notFound) {
            pdfsBefore.check(path, stat);
          }
          final hash = path == LibraryPack.path
              ? await hashFile(f)
              : (await prints.of(path))?.hash;
          if (hash == null) throw PathNotFoundException(at, const OSError());
          final file = (path: path, hash: hash, size: stat.size);
          // Its hash may be remembered from when it could be read.
          if (!folder.has(file)) await _tryReading(f);
          files.add(file);
          source[path] = f;
          stamps[path] = (stat.size, stat.modified);
        } on FileSystemException catch (e) {
          if (path == LibraryPack.path) rethrow;
          debugPrint('Left out of the backup: $path ($e)');
          // Gone since it was listed, or held by another program: as one
          // that was gone already.
          if (pdfs.contains(path) ||
              (!path.endsWith('.json') && f.existsSync())) {
            unread.add(path);
          } else {
            skipped++;
          }
        }
        lock.touch();
      }
      final gone = pdfs.difference({...onDisk.keys})..addAll(unread);
      if (gone.isNotEmpty) {
        skipped += gone.length;
        files.addAll(await _lastKnown(folder, gone));
      }
      await prints.save();

      var sent = 0;
      // Puts in the files the place lacks; false when [stopped].
      Future<bool> send() async {
        final seen = <String>{};
        final missing = [
          for (final f in files)
            if (!folder.has(f) && seen.add(f.hash)) f,
        ];
        final total = missing.fold(0, (sum, f) => sum + f.size);
        var done = 0;
        onProgress(done, total);
        if (folder.drive case final FolderDrive d when total > 0) {
          await d.needRoom(total);
        }
        for (final f in missing) {
          if (stopped()) return false;
          await beforeFile?.call();
          final at = BackupFolder.fileAt(f.hash);
          if (inMemory[f.path] case final bytes?) {
            await folder.drive.write(at, bytes);
          } else {
            final file = source[f.path]!;
            bool changed() {
              final now = file.statSync();
              return (now.size, now.modified) != stamps[f.path];
            }

            if (changed()) throw LibraryChanged(f.path);
            try {
              await folder.drive.upload(at, file);
            } on Object {
              if (changed()) throw LibraryChanged(f.path);
              rethrow;
            }
            if (changed()) {
              // Edited while it uploaded: that content isn't this hash's.
              await folder.drive.deleteAll(at);
              throw LibraryChanged(f.path);
            }
          }
          folder.added(f);
          lock.touch();
          sent += f.size;
          onProgress(done += f.size, total);
        }
        return true;
      }

      // Puts in what's missing, and then the copy naming it all, unless the
      // newest one says the same; null when [stopped].
      Future<BackupCopy?> save() async {
        if (!await send()) return null;
        final now = BackupCopy(
          deviceId: DeviceId.current,
          deviceName: DeviceName.current,
          made: DateTime.now(),
          scores: scores,
          setlists: setlists,
          parts: {
            if (settings) BackupPart.settings,
            if (bindings) BackupPart.bindings,
          },
          audio: audio,
          schema: LibraryDb.version,
          files: files,
        );
        final before = await folder.latest(now.deviceId);
        final same = before != null && before.holdsSameAs(now);
        for (final c in [if (!same) now, if (keep != null) now.keep(keep)]) {
          await beforeFile?.call();
          await folder.add(c);
        }
        return same ? before : now;
      }

      BackupCopy? copy;
      try {
        copy = await save();
      } on DriveError catch (e) {
        // Older copies the settings no longer keep only go after a save:
        // when there's no room for it, they go first.
        if (e.problem != DriveProblem.full ||
            !await folder.makeRoom(
              DeviceId.current,
              every: place.spacing,
              keep: place.checkpoints,
              undo: place.undo,
              others: others,
              needed: files,
            )) {
          rethrow;
        }
        copy = await save();
      }
      if (copy == null) return null;
      try {
        await folder.prune(
          copy.deviceId,
          every: place.spacing,
          keep: place.checkpoints,
          current: copy,
          undo: place.undo,
          others: others,
        );
      } on Object catch (e) {
        // The backup is made: old ones go next time.
        debugPrint('Could not clear old backups: $e');
      }
      return (copy: copy, skipped: skipped, sent: sent);
    },
  );
}
