import 'dart:io';

import 'package:flutter/foundation.dart';

import 'library_arrival.dart';

/// Swaps a restored backup's files, unpacked beside the library folder
/// ([staging]), for the ones there. The old files are moved aside before
/// anything new comes in, and deleted last, so a file that's in use or the
/// app closing part-way never leaves half a library: it goes back to the
/// old one, or on to the new one ([finish], at launch).
///
/// Which of the two is told by the name of the folder with the old files:
/// [_leaving] while they're being moved out, [_left] once all are. Those a
/// recovery replaces are kept, not deleted ([LibraryArrival.aside]).
class RestoreFiles {
  RestoreFiles(this.root);

  /// The library folder.
  final String root;

  Directory get staging => Directory('$root.restoring');
  Directory get _leaving => Directory('$root.replacing');
  Directory get _left => replacedIn(root);

  /// Where the files replaced last wait to be deleted or put away.
  static Directory replacedIn(String root) => Directory('$root.replaced');

  /// Moves a file; replaced in tests, by one that says it's in use.
  @visibleForTesting
  static void Function(File from, String to) move = _move;
  static void _move(File from, String to) => from.renameSync(to);

  @visibleForTesting
  static void resetMove() => move = _move;

  /// Takes the files [old] (paths inside the library folder) out and moves
  /// [incoming] in from [staging]. Throws with the library as it was when
  /// that can't be done. [ready] is called once the old files are out, just
  /// before the new library counts as the one there.
  void swap({
    required Iterable<String> old,
    required List<String> incoming,
    void Function()? ready,
  }) {
    _leaving.createSync(recursive: true);
    final waited = Stopwatch()..start();
    try {
      for (final name in {...old, ...incoming}) {
        final f = File('$root/$name');
        if (!f.existsSync()) continue;
        while (true) {
          try {
            _to(f, '${_leaving.path}/$name');
            break;
          } on FileSystemException catch (e) {
            if (!_inUse(e) || waited.elapsed > _patience) rethrow;
            sleep(const Duration(milliseconds: 50));
          }
        }
      }
      ready?.call();
      _leaving.renameSync(_left.path);
    } on Object {
      _back();
      rethrow;
    }
    final moved = <String>[];
    try {
      for (final name in incoming) {
        _to(File('${staging.path}/$name'), '$root/$name');
        moved.add(name);
      }
    } on Object {
      // Until the last is out again, a launch would go on to the new one.
      for (final name in moved.reversed) {
        _to(File('$root/$name'), '${staging.path}/$name');
      }
      _left.renameSync(_leaving.path);
      _back();
      rethrow;
    }
    _putAway();
  }

  /// Deletes the old files, or keeps them where the new library says.
  void _putAway() {
    final aside = LibraryArrival.read(root)?.aside;
    if (aside == null || _left.listSync().isEmpty) return _delete(_left);
    final kept = Directory(
      '${_left.parent.path}/${LibraryArrival.damaged}/$aside',
    );
    final waited = Stopwatch()..start();
    while (true) {
      try {
        kept.parent.createSync(recursive: true);
        _left.renameSync(kept.path);
        return;
      } on FileSystemException catch (e) {
        if (waited.elapsed > _patience) {
          // Left for the next launch.
          debugPrint('Could not put away ${_left.path}: $e');
          return;
        }
        sleep(const Duration(milliseconds: 50));
      }
    }
  }

  /// How long [swap] waits for files still being closed (Windows): a PDF
  /// just let go of is closed by PDFium's worker, a moment later.
  static const _patience = Duration(seconds: 5);

  static bool _inUse(FileSystemException e) =>
      Platform.isWindows && const [32, 33].contains(e.osError?.errorCode);

  /// Finishes, or takes back, a swap the app was closed in the middle of.
  void finish() {
    if (_leaving.existsSync()) {
      _back();
    } else if (_left.existsSync()) {
      for (final name in _namesIn(staging)) {
        _to(File('${staging.path}/$name'), '$root/$name');
      }
      _putAway();
    }
    // Also what was left when the app closed while still unpacking.
    _delete(staging);
  }

  /// The old files are still to be put away.
  bool get unfinished => _left.existsSync();

  /// Readies [staging], empty, for another backup's files. Throws while what
  /// a recovery replaced can't be put away: it may hold the only copies.
  void begin() {
    finish();
    // Its old files still there would make a launch take the new ones for
    // complete.
    if (_left.existsSync()) {
      if (LibraryArrival.read(root)?.aside != null) {
        throw FileSystemException('Could not be put away', _left.path);
      }
      _left.deleteSync(recursive: true);
    }
    if (staging.existsSync()) staging.deleteSync(recursive: true);
    staging.createSync(recursive: true);
  }

  /// Removes [staging], unless a swap still needs it.
  void end() {
    if (!_leaving.existsSync() && !_left.existsSync()) _delete(staging);
  }

  void _back() {
    for (final name in _namesIn(_leaving)) {
      _to(File('${_leaving.path}/$name'), '$root/$name');
    }
    _delete(_leaving);
  }

  static void _to(File from, String to) {
    File(to).parent.createSync(recursive: true);
    move(from, to);
  }

  static List<String> _namesIn(Directory dir) => [
    if (dir.existsSync())
      for (final e in dir.listSync(recursive: true))
        if (e is File)
          e.path
              .substring(dir.path.length + 1)
              .replaceAll(Platform.pathSeparator, '/'),
  ];

  /// What can't be deleted now goes at the next launch or restore.
  static void _delete(Directory dir) {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } on FileSystemException catch (e) {
      debugPrint('Could not delete ${dir.path}: $e');
    }
  }
}
