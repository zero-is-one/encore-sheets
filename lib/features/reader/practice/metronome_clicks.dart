import '../../../core/audio/audio_engine.dart';
import 'audio/wav.dart';

/// The metronome's clicks, loaded: the downbeat's, the other beats' and the
/// quieter one between them. Null when there's no audio output, or, without
/// [take], while another window has it.
Future<(AudioSource, AudioSource, AudioSource)?> loadClicks({
  bool take = true,
}) async {
  final e = AudioEngine.shared;
  final accent = await e.load(
    'click-accent',
    () => metronomeClick(accent: true),
    take: take,
  );
  final beat = await e.load('click', metronomeClick, take: take);
  final quiet = await e.load(
    'click-quiet',
    () => metronomeClick(quiet: true),
    take: take,
  );
  return accent == null || beat == null || quiet == null
      ? null
      : (accent, beat, quiet);
}

/// The metronome's clicks as they sound: each a voice of the audio engine
/// that repeats by itself, so they keep steady time.
class MetronomeVoices {
  /// How far ahead the first click is scheduled, so every beat of the bar
  /// lands on its sample even if scheduling them takes a moment.
  static const lead = Duration(milliseconds: 40);

  /// One repeating voice per beat of the bar while the click sounds.
  final _beats = <PlayingSound>[];

  /// One voice, repeating every beat, for each click between the beats.
  final _between = <PlayingSound>[];

  /// The quieter click, when the first beat sounded on the engine's clock,
  /// and the length of a beat; null while nothing clicks.
  (AudioSource, Duration, Duration)? _sounding;

  /// Schedules a bar of [beats], each [length], over and over. Returns when
  /// the first sounds on the engine's clock.
  Duration start(
    (AudioSource, AudioSource, AudioSource) sources, {
    required int beats,
    required Duration length,
  }) {
    final (accent, click, quiet) = sources;
    final e = AudioEngine.shared;
    final start = e.now + lead;
    for (var b = 0; b < beats; b++) {
      final h = e.repeat(
        b == 0 ? accent : click,
        at: start + length * b,
        every: length * beats,
      );
      if (h != null) _beats.add(h);
    }
    _sounding = (quiet, start, length);
    return start;
  }

  /// Schedules the clicks between the beats, [parts] to a beat with the
  /// beat's own, in step with those sounding and in place of any there were.
  /// Every beat has the same ones, so each is one voice for the whole bar.
  void clickBetween(int parts) {
    _stopBetween();
    final sounding = _sounding;
    if (sounding == null) return;
    final (quiet, start, length) = sounding;
    final e = AudioEngine.shared;
    final soonest = e.now + lead;
    for (var p = 1; p < parts; p++) {
      var at = start + length * p ~/ parts;
      // Joining beats already under way: from the next one it can make.
      if (at < soonest) {
        final late = (soonest - at).inMicroseconds / length.inMicroseconds;
        at += length * late.ceil();
      }
      final h = e.repeat(quiet, at: at, every: length);
      if (h != null) _between.add(h);
    }
  }

  void stop() {
    _beats.forEach(AudioEngine.shared.stop);
    _beats.clear();
    _stopBetween();
    _sounding = null;
  }

  void _stopBetween() {
    _between.forEach(AudioEngine.shared.stop);
    _between.clear();
  }

  /// The audio output is gone, and the beats with it. False if there were
  /// none.
  bool lost() {
    if (_beats.isEmpty) return false;
    _beats.clear();
    return true;
  }
}
