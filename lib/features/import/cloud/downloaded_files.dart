import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import 'cloud_drive.dart';

/// Files downloaded for an import, until it's done with them: the first
/// [inMemory] bytes in memory, the rest in a temporary folder, as hundreds
/// of scores don't fit in a tablet's memory.
class DownloadedFiles {
  DownloadedFiles({this.inMemory = 64 * 1024 * 1024, Directory? folder})
    : _folder =
          folder ?? Directory('${Directory.systemTemp.path}/encore_downloads');

  static final shared = DownloadedFiles();

  final int inMemory;
  final Directory _folder;
  int _held = 0;
  int _saved = 0;

  /// An earlier run's files are gone.
  bool _cleared = false;

  /// Names a Windows file can't have.
  static final _unsafe = RegExp(r'[<>:"|?*\x00-\x1F]');

  /// [bytes] as a file called [name].
  Future<XFile> keep(String name, Uint8List bytes) async {
    final file = cloudFile(name, bytes);
    if (_held + bytes.length <= inMemory ||
        (Platform.isWindows && _unsafe.hasMatch(file.name))) {
      _held += bytes.length;
      return file;
    }
    try {
      if (!_cleared) await _clear();
      // A folder of its own, so it keeps its name.
      final dir = Directory('${_folder.path}/${_saved++}');
      await dir.create(recursive: true);
      final path = [dir.path, file.name].join(Platform.pathSeparator);
      await File(path).writeAsBytes(bytes);
      return XFile(path);
    } on FileSystemException catch (e) {
      // No room, or too long a name.
      debugPrint('Could not put a download aside: $e');
      _held += bytes.length;
      return file;
    }
  }

  /// The import is done with them.
  Future<void> clear() async {
    _held = 0;
    if (_saved > 0) await _clear();
  }

  Future<void> _clear() async {
    _cleared = true;
    try {
      if (_folder.existsSync()) await _folder.delete(recursive: true);
    } on FileSystemException catch (e) {
      debugPrint('Could not clear the downloads: $e');
    }
  }
}
