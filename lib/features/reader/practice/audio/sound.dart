import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

/// Plays generated sounds (WAV bytes) and files. Silent under
/// `flutter test`, where there is no audio plugin.
class Sound {
  Sound();

  /// False in tests (no audio plugin there).
  static final bool available =
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  AudioPlayer? _player;

  AudioPlayer? get player {
    if (!available) return null;
    return _player ??= AudioPlayer();
  }

  /// Plays [bytes] once from the start, or over and over with [loop].
  Future<void> playBytes(Uint8List bytes, {bool loop = false}) =>
      playMade(Object.hashAll(bytes), () => bytes, loop: loop);

  /// Plays the sound [make] generates, made once for each [key] and then
  /// played from its file.
  Future<void> playMade(
    Object key,
    Uint8List Function() make, {
    bool loop = false,
  }) async {
    final p = player;
    if (p == null) return;
    try {
      await p.setFilePath(await _cached(key, make));
      await p.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      unawaited(p.play());
    } on Object catch (e) {
      debugPrint('Sound failed: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } on Object {
      // Nothing playing.
    }
  }

  Future<void> dispose() async {
    final p = _player;
    _player = null;
    try {
      await p?.dispose();
    } on Object {
      // Already gone.
    }
  }
}

/// Generated sounds are written once to the cache folder and played from
/// there.
final _files = <Object, Future<String>>{};

Future<String> _cached(
  Object key,
  Uint8List Function() make,
) => _files.putIfAbsent(key, () async {
  final bytes = make();
  final dir = await getTemporaryDirectory();
  final f = File(
    '${dir.path}${Platform.pathSeparator}encore_${DateTime.now().microsecondsSinceEpoch}.wav',
  );
  await f.writeAsBytes(bytes, flush: true);
  return f.path;
});

/// Forgets the generated sound files (after the cache folder is cleared).
void clearSoundCache() => _files.clear();
