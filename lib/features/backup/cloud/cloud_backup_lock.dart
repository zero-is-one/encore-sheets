import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/storage/app_storage.dart';

/// Held while a cloud backup is made, so the app and its background
/// backup (which runs in an engine of its own, in the same process) never
/// make one at once. A file beside the library folder naming the process,
/// dated again as the backup goes on: one left behind by a process that
/// was stopped, or not touched for [stale], counts for nothing.
class CloudBackupLock {
  CloudBackupLock._(this._file);

  final File _file;

  /// Longer than the largest file should take to upload.
  static const stale = Duration(minutes: 20);

  /// The lock, or null while another backup holds it.
  static CloudBackupLock? take() {
    final root = AppStorage.root!;
    final f = File(
      '${root.parent.path}${Platform.pathSeparator}cloud-backup.lock',
    );
    try {
      if (f.existsSync() &&
          f.readAsStringSync() == '$pid' &&
          DateTime.now().difference(f.lastModifiedSync()) < stale) {
        return null;
      }
      if (f.existsSync()) f.deleteSync();
      f
        ..createSync(exclusive: true)
        ..writeAsStringSync('$pid', flush: true);
      return CloudBackupLock._(f);
    } on FileSystemException catch (e) {
      debugPrint('Could not take the backup lock: $e');
      return null;
    }
  }

  void touch() {
    try {
      _file.setLastModifiedSync(DateTime.now());
    } on FileSystemException catch (e) {
      debugPrint('Could not keep the backup lock: $e');
    }
  }

  void release() {
    try {
      if (_file.existsSync()) _file.deleteSync();
    } on FileSystemException catch (e) {
      debugPrint('Could not release the backup lock: $e');
    }
  }
}
