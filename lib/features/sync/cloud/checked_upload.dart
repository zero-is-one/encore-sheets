import 'dart:io';

import '../../../core/library/file_hash.dart';
import 'sync_drive.dart';

/// Uploads [file] to [path], a place that goes by its [hash]: other devices'
/// libraries or backups may lead there too, so nothing else may ever be put
/// there. What goes up is a copy that was checked, however [file] changes
/// meanwhile. Null, with nothing uploaded, when it isn't [hash] any more.
Future<({String rev, int size})?> uploadChecked(
  SyncDrive drive,
  String path,
  File file,
  String hash,
) async {
  final dir = await Directory.systemTemp.createTemp('encore-send-');
  try {
    final copy = File('${dir.path}${Platform.pathSeparator}file');
    try {
      await file.copy(copy.path);
    } on FileSystemException {
      if (file.existsSync()) rethrow;
      return null;
    }
    if (await hashFile(copy) != hash) return null;
    return (rev: await drive.upload(path, copy), size: await copy.length());
  } finally {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // A temporary folder: the system clears it.
    }
  }
}
