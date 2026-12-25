import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'audio_engine.dart';
import 'playable_file.dart';
import 'system_pause.dart';

/// Plays one audio file. What it's told is done at once; [changes] tells of
/// what it does by itself.
abstract class FilePlayer {
  /// Gets [path] ready and tells how long it is, which is [known] already if
  /// it isn't null. Throws if it can't be played.
  Future<Duration> load(String path, {Duration? known});

  /// Asked to play, and not paused since, by anyone. Still true at the end.
  bool get playing;

  /// It got to the end.
  bool get completed;

  /// It ended before its end: the rest of the file can't be read.
  bool get broken;

  Duration get position;

  /// How long it is, as far as it's known. It can turn out otherwise once
  /// the file is opened, which [changes] tells.
  Duration get length;

  /// The system paused it or let it go on, it ended or broke off, or its
  /// [length] is another.
  Stream<void> get changes;

  /// The system has been asked by now ([askToPlay]).
  void play();
  void pause();
  void seek(Duration to);

  /// How fast it plays, keeping its pitch.
  void setSpeed(double speed);

  /// Every file playing has the same pitch: the last one set, as a ratio.
  void setPitch(double pitch);

  void setVolume(double volume);
  Future<void> dispose();
}

/// A [FilePlayer] on the [AudioEngine]: each file is a voice of its own on
/// one bus, so all of them run on one clock, and the pitch is changed once,
/// for all together.
///
/// The output can go to another window. The player then stands paused where
/// it was, and opens its file again the next time it plays.
class EngineFilePlayer implements FilePlayer {
  EngineFilePlayer() {
    _engine.onLost.add(_lost);
  }

  /// How long after it's played a sound is heard, for the pitch filter needs
  /// this much of it ahead. The same for every file, so they stay together.
  static Duration get delay =>
      _pitched ? const Duration(milliseconds: 120) : Duration.zero;

  static AudioEngine get _engine => AudioEngine.shared;
  static SoLoud get _s => SoLoud.instance;

  /// The file, and the one played for it ([PlayableFile]).
  String? _path;
  Future<bool>? _opening;
  AudioSource? _source;
  StreamSubscription<StreamSoundEvent>? _ends;
  StreamSubscription<SystemPause>? _system;
  SoundHandle? _voice;
  int _epoch = -1;

  Duration _length = Duration.zero;

  /// Where it is while no voice says so.
  Duration _at = Duration.zero;
  double _speed = 1;
  double _pitch = 1;
  double _volume = 1;
  bool _playing = false;
  bool _heldBySystem = false;
  bool _disposed = false;

  final _changes = StreamController<void>.broadcast();

  @override
  Duration get length => _length;
  @override
  Stream<void> get changes => _changes.stream;
  @override
  bool get playing => _playing;
  @override
  bool completed = false;
  @override
  bool broken = false;

  bool get _open => _source != null && _epoch == _engine.epoch;

  @override
  Future<Duration> load(String path, {Duration? known}) async {
    broken = false;
    _path = path;
    // Whether it can be played shows here, though it's opened later.
    await PlayableFile.of(path);
    if (_disposed) return Duration.zero;
    if (known != null) _length = known;
    // Another window sounding isn't cut off just to get ready.
    if (!await _opened(take: known == null) && known == null) {
      throw Exception('$path could not be opened');
    }
    return _length;
  }

  /// Opens the file, if it isn't. False when the output is another window's
  /// (see [AudioEngine.start]) or was lost meanwhile.
  Future<bool> _opened({required bool take}) {
    if (_open) return Future.value(true);
    if (!take && _engine.elsewhere) return Future.value(false);
    return _opening ??= _openIt(take).whenComplete(() => _opening = null);
  }

  Future<bool> _openIt(bool take) async {
    // Made again if the cache was cleared since.
    final file = await PlayableFile.of(_path!);
    if (_disposed) return false;
    if (!await _engine.start(take: take)) {
      if (_disposed || !take && _engine.elsewhere) return false;
      throw Exception('no audio output');
    }
    if (_disposed) return false;
    final epoch = _engine.epoch;
    final source = await _s.loadFile(file, mode: LoadMode.disk);
    if (epoch != _engine.epoch) return false;
    if (_disposed) {
      await _s.disposeSource(source);
      return false;
    }
    _source = source;
    _epoch = epoch;
    _ends = source.soundEvents.listen(_ended);
    final length = _s.getLength(source);
    if (length > Duration.zero && length != _length) {
      _length = length;
      _changes.add(null);
    }
    return true;
  }

  @override
  Duration get position {
    final v = _voice;
    if (v == null || !_open) return _at;
    final at = _s.getPosition(v);
    // It has ended, and hasn't said so yet.
    if (at == Duration.zero && !_s.getIsValidVoiceHandle(v)) return _at;
    return _at = at > _length ? _length : at;
  }

  @override
  void seek(Duration to) {
    completed = false;
    _at = to < Duration.zero ? Duration.zero : to;
    if (!_open) return;
    if (_voice case final v? when _s.getIsValidVoiceHandle(v)) {
      unawaited(_s.seek(v, _at).catchError(_failed));
      return;
    }
    // Ready, so that playing it starts at once.
    _voice = null;
    if (_playing) return _goOn();
    _hasVoice();
  }

  /// Has a voice to play, made now if need be. When none is to be had, the
  /// file is let go, to be opened again: it can be gone from the cache.
  bool _hasVoice() {
    if (!_open) return false;
    if (_voice != null) return true;
    try {
      if (completed) _at = Duration.zero;
      completed = false;
      _makeVoice();
      return true;
    } on Object catch (e) {
      _failed(e);
      _letGo();
      return false;
    }
  }

  void _letGo() {
    final source = _source;
    unawaited(_ends?.cancel());
    if (source != null && _open) unawaited(_engine.dispose(source));
    _source = _voice = null;
  }

  void _makeVoice() {
    final v = _bus().play(
      _source!,
      paused: true,
      volume: _volume,
      scale: _speed,
      preservePitch: _speed == 1 ? null : PreservePitchMode.music,
    );
    if (v.id <= 0) throw Exception('too many sounds at once');
    _voice = v;
    // Never the one left out when many sounds play.
    _s.setProtectVoice(v, true);
    if (_at > Duration.zero) unawaited(_s.seek(v, _at).catchError(_failed));
  }

  @override
  void play() {
    _playing = true;
    _heldBySystem = false;
    _system ??= _pauses.listen(_systemPauses);
    _goOn();
  }

  /// At once if it can, so that several told together start together.
  void _goOn() {
    if (_hasVoice()) return _sound();
    unawaited(_openAndPlay());
  }

  Future<void> _openAndPlay() async {
    try {
      if (!await _opened(take: true)) throw Exception('the output was lost');
      if (_disposed || !_playing) return;
      if (!_hasVoice()) throw Exception('it can not be played');
    } on Object catch (e) {
      _failed(e);
      if (_disposed || !_playing) return;
      broken = true;
      return _changes.add(null);
    }
    _sound();
  }

  void _sound() {
    try {
      _busOn(this);
      _tunePitch(_pitch);
      _s.setPause(_voice!, false);
    } on Object catch (e) {
      _failed(e);
    }
  }

  @override
  void pause() {
    _heldBySystem = false;
    _stop();
  }

  void _stop() {
    _playing = false;
    _busOff(this);
    if (_voice == null || !_open) return;
    try {
      _s.setPause(_voice!, true, fade: const Duration(milliseconds: 10));
    } on Object catch (e) {
      _failed(e);
    }
  }

  @override
  void setSpeed(double speed) {
    _speed = speed;
    final v = _voice;
    if (v == null || !_open) return;
    if (speed != 1 && !_s.getPreservePitch(v)) {
      _s.setPreservePitch(v, PreservePitchMode.music);
    }
    _s.setRelativePlaySpeed(v, speed);
  }

  @override
  void setPitch(double pitch) {
    _pitch = pitch;
    if (_playing && _open) _tunePitch(pitch);
  }

  @override
  void setVolume(double volume) {
    _volume = volume;
    if (_voice != null && _open) _s.setVolume(_voice!, volume);
  }

  void _ended(StreamSoundEvent e) {
    if (e.event != SoundEventType.handleIsNoMoreValid || e.handle != _voice) {
      return;
    }
    _voice = null;
    _busOff(this);
    broken = e.position < _length - const Duration(seconds: 1);
    completed = !broken;
    _at = broken ? e.position : _length;
    _changes.add(null);
  }

  void _systemPauses(SystemPause what) {
    if (what == SystemPause.ends) {
      if (!_heldBySystem) return;
      play();
    } else {
      // Pulled out while a call has it: it doesn't go on after.
      if (!_playing) {
        if (what == SystemPause.unplugged) _heldBySystem = false;
        return;
      }
      if (completed) return;
      _stop();
      _heldBySystem = what == SystemPause.begins;
    }
    _changes.add(null);
  }

  /// Another window has the output now.
  void _lost() {
    if (!_open) return;
    _at = position;
    unawaited(_ends?.cancel());
    _source = _voice = null;
    _sounding.clear();
    if (!_playing) return;
    _playing = false;
    _changes.add(null);
  }

  void _failed(Object e) => debugPrint('Audio: $_path: $e');

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _playing = false;
    _engine.onLost.remove(_lost);
    _busOff(this);
    unawaited(_ends?.cancel());
    unawaited(_system?.cancel());
    unawaited(_changes.close());
    final source = _source;
    if (source == null || !_open) return;
    _source = _voice = null;
    await _engine.dispose(source);
  }

  // What all of them share.

  static final _pauses = systemPauses().asBroadcastStream();

  static Bus? _shared;
  static SoundHandle? _busVoice;
  static int _sharedEpoch = -1;

  /// The players that sound. With none the bus is paused, or it would keep
  /// the device's output running.
  static final _sounding = <EngineFilePlayer>{};
  static Timer? _quiet;
  static double _shift = 1;
  static bool get _pitched => _shift != 1;

  static Bus _bus() {
    if (_shared case final b? when _sharedEpoch == _engine.epoch) return b;
    final b = _s.createMixingBus(name: 'files');
    final v = b.playOnEngine();
    if (v.id <= 0) throw Exception('too many sounds at once');
    _s
      ..setProtectVoice(v, true)
      // Else it counts as sounding even while it's paused.
      ..setInaudibleBehavior(v, false, false);
    _busVoice = v;
    _shared = b;
    _sharedEpoch = _engine.epoch;
    _shift = 1;
    return b;
  }

  static void _busOn(EngineFilePlayer p) {
    _sounding.add(p);
    _quiet?.cancel();
    _bus();
    _s.setPause(_busVoice!, false);
  }

  static void _busOff(EngineFilePlayer p) {
    if (!_sounding.remove(p) || _sounding.isNotEmpty) return;
    _quiet?.cancel();
    // Once what's still in the pitch filter has been heard.
    _quiet = Timer(const Duration(milliseconds: 500), () {
      if (_sharedEpoch != _engine.epoch || !_s.isInitialized) return;
      _s.setPause(_busVoice!, true);
    });
  }

  static void _tunePitch(double to) {
    if (to == _shift) return;
    const fade = Duration(milliseconds: 20);
    final filter = _bus().filters.pitchShiftFilter;
    if (to == 1) {
      unawaited(filter.deactivate(fade: fade));
    } else {
      if (!_pitched) filter.activate(fade: fade);
      filter.shift().value = to;
    }
    _shift = to;
  }
}
