import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'ios_session.dart';

export 'package:flutter_soloud/flutter_soloud.dart'
    show AudioSource, SoundHandle;

/// The app's mixer for short sounds made in the app (metronome clicks,
/// piano notes): one low-latency output that plays many sounds at once,
/// from memory, with sample-exact scheduling. Long recordings (takes, the
/// linked track) play through `just_audio` instead.
///
/// Silent under `flutter test`, where there is no native audio: [start]
/// returns false and every call does nothing.
class AudioEngine {
  AudioEngine._() : _open = null;

  /// One whose output [open] opens, in tests.
  @visibleForTesting
  AudioEngine.test(Future<void> Function() open) : _open = open;

  final Future<void> Function()? _open;

  static final shared = AudioEngine._();

  /// False in tests (no native audio there).
  static final bool available =
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  SoLoud get _s => SoLoud.instance;

  Future<bool>? _starting;
  bool _ready = false;
  final _sources = <Object, Future<AudioSource?>>{};

  /// Opens the output once; later calls wait for the first. False when
  /// there is no audio (tests) or the device couldn't be opened; the next
  /// call then tries again.
  ///
  /// With no audio nothing is cached: a future kept from one test's fake
  /// clock never completes in the next test.
  Future<bool> start() =>
      available || _open != null ? _starting ??= _start() : Future.value(false);

  Future<bool> _start() async {
    try {
      await prepareIosSession();
      // A small buffer keeps a key press close to its sound.
      await (_open?.call() ?? _s.init(bufferSize: 512));
      _ready = true;
    } on Object catch (e) {
      debugPrint('Audio engine failed to start: $e');
      _starting = null;
    }
    return _ready;
  }

  /// How loud each of [count] equal stretches of the file at [path] is,
  /// for drawing it. Null for one it can't read (it knows WAV, MP3 and
  /// FLAC). Needs no output, so it doesn't open one.
  Future<List<double>?> loudness(String path, int count) async {
    if (!available) return null;
    try {
      return await _s.readSamplesFromFile(path, count, average: true);
    } on Object catch (e) {
      debugPrint('Loudness of $path: $e');
      return null;
    }
  }

  /// Loads the sound [make] generates (WAV bytes), once for each [key],
  /// held decoded in memory. Null when there is no audio; a failure isn't
  /// kept, so the next call tries again.
  Future<AudioSource?> load(Object key, Uint8List Function() make) => !available
      ? Future.value()
      : _sources.putIfAbsent(key, () async {
          if (await start()) {
            try {
              return await _s.loadMem('$key', make());
            } on Object catch (e) {
              debugPrint('Sound $key failed to load: $e');
            }
          }
          unawaited(_sources.remove(key));
          return null;
        });

  /// Like [load] for bytes made already (a rendered piano note).
  Future<AudioSource?> loadBytes(Object key, Uint8List bytes) =>
      load(key, () => bytes);

  /// Plays [source] now, at [volume] and [speed] (which also shifts the
  /// pitch), over and over with [loop].
  SoundHandle? play(
    AudioSource source, {
    double volume = 1,
    double speed = 1,
    bool loop = false,
  }) {
    if (!_ready) return null;
    try {
      final h = _s.play(source, volume: volume, looping: loop, paused: true);
      if (speed != 1) _s.setRelativePlaySpeed(h, speed);
      _s.setPause(h, false);
      return h;
    } on Object catch (e) {
      debugPrint('Sound failed to play: $e');
      return null;
    }
  }

  /// The engine's clock, for [repeat]. Zero when there is no audio.
  Duration get now => _ready ? _s.getEngineTime() : Duration.zero;

  /// Plays [source] at [at] on the engine's clock ([now]), then again every
  /// [every], each pass on its exact sample, until the handle is stopped.
  SoundHandle? repeat(
    AudioSource source, {
    required Duration at,
    required Duration every,
    double volume = 1,
  }) {
    if (!_ready) return null;
    try {
      return _s.playScheduled(source, at, repeatEvery: every, volume: volume);
    } on Object catch (e) {
      debugPrint('Sound failed to repeat: $e');
      return null;
    }
  }

  void stop(SoundHandle? h) {
    if (h == null || !_ready) return;
    unawaited(_s.stop(h).catchError((Object _) {}));
  }

  /// Fades [h] to [volume] over [time].
  void fadeTo(SoundHandle h, double volume, Duration time) {
    if (!_ready) return;
    try {
      _s.fadeVolume(h, volume, time);
    } on Object {
      // Already finished.
    }
  }

  /// Fades [h] to silence over [time], then stops it.
  void fadeOut(SoundHandle? h, Duration time) {
    if (h == null || !_ready) return;
    try {
      _s
        ..fadeVolume(h, 0, time)
        ..scheduleStop(h, time);
    } on Object {
      // Already finished.
    }
  }

  /// A sine oscillator, generated live on the audio thread: set its pitch
  /// with [setFrequency], even while it plays. Null when there is no audio.
  Future<AudioSource?> sine() async {
    if (!await start()) return null;
    try {
      return await _s.loadWaveform(WaveForm.sin, false, 1, 0);
    } on Object catch (e) {
      debugPrint('Oscillator failed to load: $e');
      return null;
    }
  }

  /// Sets [oscillator]'s pitch; a playing one glides to it.
  void setFrequency(AudioSource oscillator, double hz) {
    if (!_ready) return;
    try {
      _s.setWaveformFreq(oscillator, hz);
    } on Object catch (e) {
      debugPrint('Oscillator failed to retune: $e');
    }
  }

  /// Forgets [source] (an oscillator from [sine]).
  Future<void> dispose(AudioSource source) async {
    if (_ready) await _s.disposeSource(source).catchError((Object _) {});
  }

  /// Forgets the sound loaded for [key].
  Future<void> unload(Object key) async {
    final source = await _sources.remove(key);
    if (source != null && _ready) {
      await _s.disposeSource(source).catchError((Object _) {});
    }
  }
}
