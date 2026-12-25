import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'audio_owner.dart';
import 'ios_session.dart';

export 'package:flutter_soloud/flutter_soloud.dart' show AudioSource;

/// A sound playing here. It means nothing once the output has been opened
/// again ([AudioEngine.epoch]): the numbers are given out anew then, and
/// this one's could be another sound's.
class PlayingSound {
  PlayingSound._(this._handle, this._epoch);
  final SoundHandle _handle;
  final int _epoch;
}

/// The app's mixer: one low-latency output that plays many sounds at once,
/// with sample-exact scheduling. Short sounds made in the app (metronome
/// clicks, piano notes) play from memory; the Audio tool's files play
/// through it with a player each (`file_player.dart`).
///
/// The app's windows share one output, which only one of them has at a time
/// ([AudioOwner]): when another takes it, everything here ends ([onLost]).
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

  /// False in tests: they make no sound, but for those that switch it on.
  static bool get available => _available;
  static bool _available =
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  @visibleForTesting
  static set available(bool to) => _available = to;

  SoLoud get _s => SoLoud.instance;

  Future<bool>? _starting;
  Future<void>? _releasing;
  bool _closed = false;
  bool _ready = false;
  final _sources = <Object, Future<AudioSource?>>{};

  late final _owner = AudioOwner(release);

  /// Told when the output goes to another window: every source and sound
  /// from here is gone by then, and mustn't be used again.
  final onLost = <VoidCallback>{};

  /// Counts the times the output was opened here. Sources and sounds only
  /// mean something while it's the same.
  int epoch = 0;

  /// Another window of the app has the output.
  bool get elsewhere => available && _owner.elsewhere;

  /// Opens the output once; later calls wait for the first. False when
  /// there is no audio (tests) or the device couldn't be opened; the next
  /// call then tries again. Another window that has the output loses it,
  /// unless [take] is off (getting ready, not about to sound): then it's
  /// false too.
  ///
  /// With no audio nothing is cached: a future kept from one test's fake
  /// clock never completes in the next test.
  Future<bool> start({bool take = true}) {
    if (!available && _open == null || _closed || !take && elsewhere) {
      return Future.value(false);
    }
    // Letting go: that's finished first, or what is opened now would end
    // with it, or have no owner.
    if (_releasing case final r?) return r.then((_) => start(take: take));
    return _starting ??= _start();
  }

  /// Lets go of the output for good: this window closes. Native code must
  /// not call into a window that's gone.
  Future<void> close() {
    _closed = true;
    return release();
  }

  /// Lets go of the output: another window wants it.
  Future<void> release() => _releasing ??= _release().whenComplete(() {
    _releasing = null;
  });

  Future<void> _release() async {
    if (_starting == null) return _owner.leave();
    // Opening: closed once that's done.
    await _starting;
    for (final f in [...onLost]) {
      f();
    }
    _ready = false;
    _starting = null;
    _sources.clear();
    epoch++;
    try {
      await _s.deinitAsync();
    } on Object catch (e) {
      debugPrint('Audio engine failed to stop: $e');
    }
    _owner.leave();
  }

  Future<bool> _start() async {
    try {
      await _owner.take();
      await prepareIosSession();
      // A small buffer keeps a key press close to its sound.
      await (_open?.call() ?? _openOutput());
      _ready = true;
    } on Object catch (e) {
      debugPrint('Audio engine failed to start: $e');
      _starting = null;
    }
    return _ready;
  }

  Future<void> _openOutput() async {
    await _s.init(bufferSize: 512);
    // Sounds paused or due later count too: a metronome bar, a score's
    // recordings and a chord are more than the 16 it starts with.
    _s.setMaxActiveVoiceCount(64);
  }

  PlayingSound? _sound(SoundHandle h) {
    // None left to give.
    if (h.id <= 0) return null;
    return PlayingSound._(h, epoch);
  }

  bool _plays(PlayingSound? sound) =>
      sound != null && _ready && sound._epoch == epoch;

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
  /// held decoded in memory. Null when there is no audio (see [start] for
  /// [take]); a failure isn't kept, so the next call tries again.
  Future<AudioSource?> load(
    Object key,
    Uint8List Function() make, {
    bool take = true,
  }) => !available || !take && elsewhere
      ? Future.value()
      : _sources.putIfAbsent(key, () async {
          if (await start(take: take)) {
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
  PlayingSound? play(
    AudioSource source, {
    double volume = 1,
    double speed = 1,
    bool loop = false,
  }) {
    if (!_ready) return null;
    try {
      final h = _s.play(source, volume: volume, looping: loop, paused: true);
      if (h.id <= 0) return null;
      if (speed != 1) _s.setRelativePlaySpeed(h, speed);
      _s.setPause(h, false);
      return _sound(h);
    } on Object catch (e) {
      debugPrint('Sound failed to play: $e');
      return null;
    }
  }

  /// The engine's clock, for [repeat]. Zero when there is no audio.
  Duration get now => _ready ? _s.getEngineTime() : Duration.zero;

  /// Plays [source] at [at] on the engine's clock ([now]), then again every
  /// [every], each pass on its exact sample, until the handle is stopped.
  PlayingSound? repeat(
    AudioSource source, {
    required Duration at,
    required Duration every,
    double volume = 1,
  }) {
    if (!_ready) return null;
    try {
      return _sound(
        _s.playScheduled(source, at, repeatEvery: every, volume: volume),
      );
    } on Object catch (e) {
      debugPrint('Sound failed to repeat: $e');
      return null;
    }
  }

  void stop(PlayingSound? sound) {
    if (!_plays(sound)) return;
    unawaited(_s.stop(sound!._handle).catchError((Object _) {}));
  }

  /// Fades [sound] to [volume] over [time].
  void fadeTo(PlayingSound sound, double volume, Duration time) {
    if (!_plays(sound)) return;
    try {
      _s.fadeVolume(sound._handle, volume, time);
    } on Object {
      // Already finished.
    }
  }

  /// Fades [sound] to silence over [time], then stops it.
  void fadeOut(PlayingSound? sound, Duration time) {
    if (!_plays(sound)) return;
    try {
      _s
        ..fadeVolume(sound!._handle, 0, time)
        ..scheduleStop(sound._handle, time);
    } on Object {
      // Already finished.
    }
  }

  /// A sine oscillator, generated live on the audio thread: set its pitch
  /// with [setFrequency], even while it plays. Null when there is no audio.
  Future<AudioSource?> sine({bool take = true}) async {
    if (!await start(take: take)) return null;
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
