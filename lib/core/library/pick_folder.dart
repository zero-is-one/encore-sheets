import 'dart:io';

import 'package:flutter/foundation.dart';

import '../storage/app_storage.dart';

/// The folder files were last picked from, where every file picker of the
/// app starts. It's beside the library folder: of this device only, so not
/// in backups or sync.
///
/// Only on computers: Android's picker keeps its own (FilePicker.kt), and
/// iPadOS says nothing about where a file came from, but its picker goes
/// back there by itself.
abstract final class PickFolder {
  static const fileName = 'last-picked-folder.txt';

  /// How long a folder may take to answer: a network drive may be gone.
  static const _patience = Duration(seconds: 1);

  static File? get _file {
    final root = AppStorage.root;
    if (root == null) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows || TargetPlatform.macOS || TargetPlatform.linux =>
        File('${root.parent.path}${Platform.pathSeparator}$fileName'),
      _ => null,
    };
  }

  /// The folder, if it's still there; null: wherever the system starts.
  static Future<String?> last() async {
    final f = _file;
    if (f == null) return null;
    try {
      if (!f.existsSync()) return null;
      final folder = (await f.readAsString()).trim();
      if (folder.isEmpty) return null;
      // Not existsSync: a lost network drive would hold up the app.
      // ignore: avoid_slow_async_io
      final there = await Directory(folder)
          .exists()
          .timeout(_patience, onTimeout: () => false);
      return there ? folder : null;
    } on Object catch (e) {
      debugPrint('Could not read the folder last picked from: $e');
      return null;
    }
  }

  /// The file at [path] was picked.
  static Future<void> remember(String path) async {
    final f = _file;
    if (f == null) return;
    try {
      await f.writeAsString(File(path).parent.path, flush: true);
    } on FileSystemException catch (e) {
      debugPrint('Could not keep the folder last picked from: $e');
    }
  }
}
