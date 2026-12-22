import 'dart:async';

import 'audio_engine.dart';

/// A steady sine tone generated live by the [AudioEngine]: it starts at
/// once, plays for as long as it's on, and changes pitch while it sounds
/// without a gap.
class LiveTone {
  LiveTone({this.volume = 0.45});

  final double volume;

  /// Fades in and out over this, so starting and stopping don't click.
  static const _fade = Duration(milliseconds: 30);

  AudioEngine get _engine => AudioEngine.shared;
  Future<AudioSource?>? _source;
  SoundHandle? _handle;
  double _hz = 440;

  /// Counts plays and stops, so a play still loading after a stop gives up.
  int _run = 0;

  Future<AudioSource?> _oscillator() => _source ??= _engine.sine().then((s) {
    // Not kept: the next use tries again.
    if (s == null) _source = null;
    return s;
  });

  /// Opens the output and makes the oscillator, so [play] sounds at once.
  Future<void> prepare() => _oscillator();

  /// Plays at [hz], or moves a playing tone to it.
  Future<void> play(double hz) async {
    _hz = hz;
    final run = ++_run;
    final source = await _oscillator();
    if (source == null || run != _run) return;
    // Not [hz]: retuned while the output opened.
    _engine.setFrequency(source, _hz);
    if (_handle != null) return;
    final h = _engine.play(source, volume: 0, loop: true);
    if (h == null) return;
    _handle = h;
    _engine.fadeTo(h, volume, _fade);
  }

  /// Retunes a playing tone to [hz] (or the next one, if it isn't playing).
  set frequency(double hz) {
    _hz = hz;
    if (_handle == null) return;
    unawaited(
      _oscillator().then((s) {
        if (s != null) _engine.setFrequency(s, _hz);
      }),
    );
  }

  void stop() {
    _run++;
    _engine.fadeOut(_handle, _fade);
    _handle = null;
  }

  Future<void> dispose() async {
    stop();
    final source = await _source;
    _source = null;
    if (source != null) {
      // Let the fade out finish first.
      await Future<void>.delayed(_fade * 2);
      await _engine.dispose(source);
    }
  }
}
