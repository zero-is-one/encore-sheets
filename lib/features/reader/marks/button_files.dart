import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../../../core/storage/app_storage.dart';
import 'score_marks.dart';

/// The files "Open file" buttons open, copied where the picker only gives a
/// passing copy (Android, iPad) or passing access (Mac). They're beside the
/// library folder, each in a folder of its own, and stay on this device:
/// neither synced nor backed up. A button's value is the copy's full path.
abstract final class ButtonFiles {
  static const _folder = 'button-files';

  /// In a copy's folder since no button opens it.
  static const _unused = '.unused';

  /// How long a copy stays after that: its button may come back with an
  /// undo, a restore or an earlier version.
  static const keep = Duration(days: 30);

  static Directory? get _dir {
    final root = AppStorage.root;
    return root == null
        ? null
        : Directory('${root.parent.path}${Platform.pathSeparator}$_folder');
  }

  /// Whether the path a file is chosen by may stop working.
  @visibleForTesting
  static bool copies = !Platform.isWindows && !Platform.isLinux;

  /// What a button that opens the chosen [file] has as its value: the path
  /// of a copy where one is needed, if there's room for it.
  static Future<String> valueFor(XFile file) async {
    final dir = _dir;
    if (!copies || dir == null) return file.path;
    final id =
        DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
        math.Random().nextInt(1 << 20).toRadixString(36);
    final into = Directory('${dir.path}${Platform.pathSeparator}$id');
    try {
      await into.create(recursive: true);
      final name = file.path.split(Platform.pathSeparator).last;
      final to = '${into.path}${Platform.pathSeparator}$name';
      await File(file.path).copy(to);
      return to;
    } on FileSystemException catch (e) {
      debugPrint('Could not keep a copy of a button’s file: $e');
      _delete(into);
      return file.path;
    }
  }

  /// Where the file at [path] (a button's value) is now: an update of the
  /// app may move its storage (iPad).
  static String pathOf(String path) {
    final kept = _kept(path);
    if (kept == null || _dir == null) return path;
    final now = [_dir!.path, ...kept].join(Platform.pathSeparator);
    return File(now).existsSync() ? now : path;
  }

  /// The folder and name of a copy at [path]; null when it's none.
  static List<String>? _kept(String path) {
    final parts = path.split(RegExp(r'[/\\]'));
    final i = parts.length - 3;
    return i >= 0 && parts[i] == _folder ? parts.sublist(i + 1) : null;
  }

  /// Deletes the copies no button has opened for [keep] (at launch).
  static void clearUnused() {
    final dir = _dir;
    if (dir == null || !dir.existsSync()) return;
    final used = _used();
    for (final e in dir.listSync().whereType<Directory>()) {
      final id = e.path.split(Platform.pathSeparator).last;
      final mark = File('${e.path}${Platform.pathSeparator}$_unused');
      try {
        if (used.contains(id)) {
          if (mark.existsSync()) mark.deleteSync();
        } else if (!mark.existsSync()) {
          mark.writeAsStringSync('');
        } else if (DateTime.now().difference(mark.lastModifiedSync()) > keep) {
          _delete(e);
        }
      } on FileSystemException {
        // Next time.
      }
    }
  }

  /// The folders of the copies that buttons open, in the Trash too.
  static Set<String> _used() => {
    for (final id in AppStorage.scoresWithMarks(ButtonAction.file.name))
      for (final b
          in (AppStorage.read('marks/$id')?['buttons'] as List?) ?? const [])
        if (b case {'value': final String v}) ?_kept(v)?.first,
  };

  static void _delete(Directory d) {
    try {
      if (d.existsSync()) d.deleteSync(recursive: true);
    } on FileSystemException {
      // In use: next time.
    }
  }
}

/// The address the system opens the file at [path] by (or at a file://
/// address). On Windows it's decoded twice on its way there, so a "%" in the
/// name is written to survive that.
Uri fileToLaunch(String path, {bool? windows}) {
  final onWindows = windows ?? Platform.isWindows;
  final file = path.startsWith('file://')
      ? Uri.parse(path).toFilePath(windows: onWindows)
      : path;
  return Uri.file(
    onWindows ? file.replaceAll('%', '%25') : file,
    windows: onWindows,
  );
}
