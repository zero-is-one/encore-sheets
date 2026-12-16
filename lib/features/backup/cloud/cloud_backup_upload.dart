import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/device_id.dart';
import '../../../core/device_name.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../sync/local/fingerprints.dart';
import 'cloud_backup_folder.dart';
import 'cloud_backup_lock.dart';

/// A backup that was made, and how many files belonged in it but couldn't
/// be read.
typedef MadeBackup = ({CloudBackupInfo info, int skipped});

/// Throws a [FileSystemException] when [f] can't be read.
Future<void> _tryReading(File f) async {
  final open = await f.open();
  try {
    await open.read(1);
  } finally {
    await open.close();
  }
}

/// Uploads what [folder] lacks of the library's files that [include] lets
/// in, then adds the backup and clears old ones. Null when [stopped] part
/// way. [onProgress] gets the bytes done and to do.
///
/// A file that can't be read is left out and counted, rather than keeping
/// everything else from being backed up. The library itself isn't: without
/// it there's no backup.
Future<MadeBackup?> uploadCloudBackup({
  required CloudBackupFolder folder,
  required CloudBackupLock lock,
  required bool settings,
  required bool bindings,
  required bool audio,
  required bool Function(String path) include,
  required bool Function() stopped,
  required void Function(int done, int total) onProgress,
}) {
  final prints = Fingerprints.load();
  return Backups.withContents(
    settings: settings,
    bindings: bindings,
    include: include,
    (onDisk, made) async {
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
          final hash = path == LibraryDb.fileName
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
          if (path == LibraryDb.fileName) rethrow;
          debugPrint('Left out of the cloud backup: $path ($e)');
          skipped++;
        }
        lock.touch();
      }
      await prints.save();

      final seen = <String>{};
      final missing = [
        for (final f in files)
          if (!folder.has(f) && seen.add(f.hash)) f,
      ];
      final total = missing.fold(0, (sum, f) => sum + f.size);
      var done = 0;
      onProgress(done, total);
      for (final f in missing) {
        if (stopped()) return null;
        final at = CloudBackupFolder.fileAt(f.hash);
        if (inMemory[f.path] case final bytes?) {
          await folder.drive.write(at, bytes);
        } else {
          final file = source[f.path]!;
          await folder.drive.upload(at, file);
          final now = file.statSync();
          if ((now.size, now.modified) != stamps[f.path]) {
            // Edited while it uploaded: that content isn't this hash's.
            await folder.drive.delete(at);
            throw StateError('${f.path} changed during the backup');
          }
        }
        lock.touch();
        onProgress(done += f.size, total);
      }
      final library = Library.shared;
      final info = CloudBackupInfo(
        deviceId: DeviceId.current,
        deviceName: DeviceName.current,
        made: DateTime.now(),
        scores: library.scores.length,
        setlists: library.setlists.length,
        parts: {
          if (settings) BackupPart.settings,
          if (bindings) BackupPart.bindings,
        },
        audio: audio,
        schema: LibraryDb.version,
        files: files,
      );
      await folder.add(info);
      try {
        await folder.prune(info.deviceId);
      } on Object catch (e) {
        // The backup is made: old ones go next time.
        debugPrint('Could not clear old cloud backups: $e');
      }
      return (info: info, skipped: skipped);
    },
  );
}
