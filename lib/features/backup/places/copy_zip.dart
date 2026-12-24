import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/device_id.dart';
import '../../../core/known_problem.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/library_recovery.dart';
import '../../sync/local/fingerprints.dart';
import 'backup_folder.dart';
import 'backup_places.dart';
import 'folder_drive.dart';
import 'library_pack.dart';
import 'restore_source.dart';

/// Makes one backup file at [out] of [copy] in [folder], for what reads
/// backup files: merging it into this library, and recovery. Files the
/// library has already, unchanged, aren't downloaded ([library] false: it
/// isn't open, so it's not asked; a damaged PDF or recording is then left
/// out). [onProgress] gets 0–1.
Future<void> zipCopy(
  BackupFolder folder,
  BackupCopy copy,
  File out, {
  bool library = true,
  void Function(double)? onProgress,
}) async {
  if (copy.tooNew) throw const BackupTooNew();
  final staging = Directory('${out.path}.files');
  if (staging.existsSync()) staging.deleteSync(recursive: true);
  await staging.create(recursive: true);
  try {
    final prints = library ? Fingerprints.load() : null;
    final drive = folder.drive;
    final files = <String, String>{};
    final total = copy.bytes;
    var done = 0;
    for (final (i, f) in copy.files.indexed) {
      if ((await prints?.of(f.path))?.hash == f.hash) {
        files[f.path] = AppStorage.file(f.path).path;
      } else if (drive is FolderDrive) {
        try {
          files[f.path] = (await RestoreSource.inPlace(drive, f)).path;
        } on BackupFileLost catch (e) {
          // Every copy there may name it: without it, a recovery still brings
          // back the rest.
          if (library || !_canLack(f.path)) rethrow;
          debugPrint('Left out of the recovery: $e');
        }
      } else {
        final to = File('${staging.path}${Platform.pathSeparator}$i');
        await RestoreSource.fetch(drive, f, to);
        files[f.path] = to.path;
      }
      if (files.remove(LibraryPack.path) case final packed?) {
        final db = File('${staging.path}${Platform.pathSeparator}$i.db');
        await LibraryPack.unpack(File(packed), db);
        files[LibraryDb.fileName] = db.path;
      }
      done += f.size;
      if (total > 0) onProgress?.call(done / total);
    }
    await Backups.pack(
      out,
      files,
      settings: copy.parts.contains(BackupPart.settings),
      bindings: copy.parts.contains(BackupPart.bindings),
    );
  } finally {
    if (staging.existsSync()) staging.deleteSync(recursive: true);
  }
}

bool _canLack(String path) =>
    path.toLowerCase().endsWith('.pdf') || BackupContents.isAudio(path);

/// An empty folder for a backup file that's only needed for a while.
Future<Directory> scratchFolder(String name) async {
  final dir = Directory(
    '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}$name',
  );
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  return dir.create(recursive: true);
}

/// The backups on this device and its drives, for the recovery screen:
/// the library didn't open, so nothing that needs it is used.
Future<List<RecoveryCopy>> recoveryCopies() async {
  final places = BackupPlaces.shared..load();
  final out = <RecoveryCopy>[];
  for (final p in places.places) {
    if (p.kind == PlaceKind.cloud) continue;
    final BackupFolder folder;
    final List<BackupCopy> found;
    try {
      folder = await places.openFolder(p.where);
      found = await folder.list();
    } on Object {
      // Its drive isn't there: the others may be.
      continue;
    }
    for (final c in found) {
      if (c.scores == 0 || c.tooNew) continue;
      out.add((
        device: c.deviceId == DeviceId.current ? null : c.deviceName,
        made: c.made,
        kind: c.kept ? RecoveryKind.manual : RecoveryKind.automatic,
        scores: c.scores,
        open: () async {
          // Beside the library: the temporary folder may be on a full disk.
          final zip = File(
            '${AppStorage.root!.parent.path}${Platform.pathSeparator}'
            '${Backups.recoveryZip}',
          );
          if (zip.existsSync()) zip.deleteSync();
          try {
            await zipCopy(folder, c, zip, library: false);
          } on BackupFileLost catch (e) {
            throw DamagedCopy('$e');
          }
          return zip;
        },
      ));
    }
  }
  return out;
}
