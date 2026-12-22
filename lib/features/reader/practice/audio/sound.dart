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

  /// What the player has loaded (with [_loadedLoop]), so playing it again
  /// doesn't load it again.
  Object? _loaded;
  bool _loadedLoop = false;

  /// Loads the sound [make] generates (made once for each [key]) without
  /// playing it, so [playMade] starts at once. False if it can't be loaded.
  /// Loading the first sound creates the player, writes the file and opens
  /// it, which can take a moment.
  Future<bool> load(
    Object key,
    Uint8List Function() make, {
    bool loop = false,
  }) {
    if (_loaded == key && _loadedLoop == loop) return Future.value(true);
    // Already loading it (a preload, then Start): wait for that one.
    if (_loading case (final k, final l, final f) when k == key && l == loop) {
      return f;
    }
    final f = _load(key, make, loop);
    _loading = (key, loop, f);
    unawaited(
      f.whenComplete(() {
        if (_loading?.$3 == f) _loading = null;
      }),
    );
    return f;
  }

  (Object, bool, Future<bool>)? _loading;

  Future<bool> _load(Object key, Uint8List Function() make, bool loop) async {
    final p = player;
    if (p == null) return false;
    try {
      _loaded = null;
      await p.setFilePath(await cachedSound(key, make));
      await p.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      _loaded = key;
      _loadedLoop = loop;
      return true;
    } on Object catch (e) {
      debugPrint('Sound failed: $e');
      // Its file may be gone: made again next time.
      unawaited(_files.remove(key));
      return false;
    }
  }

  /// Plays the sound [make] generates from the start, made once for each
  /// [key] and then played from its file.
  Future<void> playMade(
    Object key,
    Uint8List Function() make, {
    bool loop = false,
  }) async {
    final p = player;
    if (p == null || !await load(key, make, loop: loop)) return;
    try {
      await p.seek(Duration.zero);
      unawaited(p.play());
    } on Object catch (e) {
      debugPrint('Sound failed: $e');
    }
  }

  Future<void> stop() async {
    // Stopping releases the player's resources: load again next time.
    _loaded = null;
    _loading = null;
    try {
      await _player?.stop();
    } on Object {
      // Nothing playing.
    }
  }

  Future<void> dispose() async {
    final p = _player;
    _player = null;
    _loaded = null;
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

/// The file of the sound [make] generates, made once for each [key]. One
/// that couldn't be written is tried again the next time.
@visibleForTesting
Future<String> cachedSound(Object key, Uint8List Function() make) {
  if (_files[key] case final made?) return made;
  final file = _write(make);
  _files[key] = file;
  unawaited(
    file.then<void>(
      (_) {},
      onError: (Object _) {
        if (_files[key] == file) _files.remove(key);
      },
    ),
  );
  return file;
}

Future<String> _write(Uint8List Function() make) async {
  final bytes = make();
  final dir = await getTemporaryDirectory();
  final f = File(
    '${dir.path}${Platform.pathSeparator}encore_${DateTime.now().microsecondsSinceEpoch}.wav',
  );
  await f.writeAsBytes(bytes, flush: true);
  return f.path;
}

/// Forgets the generated sound files (after the cache folder is cleared).
void clearSoundCache() => _files.clear();
