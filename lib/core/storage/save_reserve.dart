import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'app_storage.dart';
import 'disk_space.dart';

/// Room set aside for saving on a full device: a file of nothing beside
/// the library folder (so never in a backup, a restore or a sync), deleted
/// the moment a save finds no room ([release]) and made again once there's
/// plenty ([make]).
abstract final class SaveReserve {
  static const fileName = 'save-reserve';

  /// How big it is.
  @visibleForTesting
  static int bytes = 20 * 1024 * 1024;

  /// How much must be free to make it: comfortably more than it takes.
  static int get needs => bytes * 5;

  static File? get file {
    final root = AppStorage.root;
    return root == null
        ? null
        : File('${root.parent.path}${Platform.pathSeparator}$fileName');
  }

  /// Goes up with each [release], which stops a [make] under way.
  static int _turn = 0;
  static bool _making = false;

  /// Whether there's plenty of room again; null when that can't be read.
  static Future<bool?> hasRoom() async {
    final f = file;
    if (f == null) return null;
    final free = await DiskSpace.freeAt(f.parent.path);
    return free == null ? null : free >= needs;
  }

  /// Makes the file if it's not there and there's plenty of room. Never
  /// throws: the app does without it.
  static Future<void> make() async {
    final f = file;
    if (f == null || _making || AppStorage.readOnly) return;
    _making = true;
    final turn = _turn;
    final part = File('${f.path}.tmp');
    try {
      if (f.existsSync() && f.lengthSync() >= bytes) return;
      if (await hasRoom() == false || turn != _turn) return;
      final out = await part.open(mode: FileMode.write);
      try {
        // Noise, so no file system saves itself the space by compressing
        // it or leaving it out.
        final noise = Random();
        final block = Uint32List(256 * 1024);
        for (var left = bytes; left > 0; left -= block.lengthInBytes) {
          if (turn != _turn) break;
          for (var i = 0; i < block.length; i++) {
            block[i] = noise.nextInt(1 << 32);
          }
          await out.writeFrom(
            block.buffer.asUint8List(),
            0,
            min(left, block.lengthInBytes),
          );
        }
        await out.flush();
      } finally {
        await out.close();
      }
      if (turn == _turn) await part.rename(f.path);
    } on Object catch (e) {
      debugPrint('Could not set space aside: $e');
    } finally {
      _making = false;
      _delete(part);
    }
  }

  /// Gives the room back; true if there was any.
  static bool release() {
    _turn++;
    final f = file;
    return f != null && _delete(f);
  }

  static bool _delete(File f) {
    try {
      if (!f.existsSync()) return false;
      f.deleteSync();
      return true;
    } on FileSystemException catch (e) {
      debugPrint('Could not delete ${f.path}: $e');
      return false;
    }
  }
}
