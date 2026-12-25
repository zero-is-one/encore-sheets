import 'dart:async';
import 'dart:ui';

import 'audio_engine.dart';

/// A steady sine tone generated live by the [AudioEngine]: it starts at
/// once, plays for as long as it's on, and changes pitch while it sounds
/// without a gap.
class LiveTone {
  LiveTone({this.volume = 0.45}) {
    _engine.onLost.add(_lost);
  }

  final double volume;

  /// Fades in and out over this, so starting and stopping don't click.
  static const _fade = Duration(milliseconds: 30);

  AudioEngine get _engine => AudioEngine.shared;
  Future<AudioSource?>? _source;
  PlayingSound? _handle;
  double _hz = 440;

  /// Asked to play, also while the output still opens.
  bool _on = false;

  /// Counts plays and stops, so a play still loading after a stop gives up.
  int _run = 0;

  /// The output went to another window, and the tone with it.
  VoidCallback? onLost;

  void _lost() {
    final played = _on;
    _on = false;
    _run++;
    _source = null;
    _handle = null;
    if (played) onLost?.call();
  }

  Future<AudioSource?> _oscillator({bool take = true}) =>
      _source ??= _engine.sine(take: take).then((s) {
        // Not kept: the next use tries again.
        if (s == null) _source = null;
        return s;
      });

  /// Opens the output and makes the oscillator, so [play] sounds at once.
  /// Not while another window has the output.
  Future<void> prepare() =>
      _engine.elsewhere ? Future.value() : _oscillator(take: false);

  /// Plays at [hz], or moves a playing tone to it.
  Future<void> play(double hz) async {
    _hz = hz;
    _on = true;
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
    _on = false;
    _run++;
    _engine.fadeOut(_handle, _fade);
    _handle = null;
  }

  Future<void> dispose() async {
    _engine.onLost.remove(_lost);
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
