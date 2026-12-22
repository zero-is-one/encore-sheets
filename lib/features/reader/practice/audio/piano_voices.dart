import '../../../../core/audio/audio_engine.dart';
import 'piano_output.dart';

/// The piano's sound: MIDI-style note-on and note-off. This base class is
/// silent (tests, web); [PianoVoices.forDevice] makes the real one.
class PianoVoices {
  PianoVoices();

  /// SoundFont piano notes played through the audio engine, or silence
  /// where there's no native audio.
  factory PianoVoices.forDevice() => AudioEngine.available
      ? SampledVoices(EnginePianoOutput())
      : PianoVoices();

  /// The piano is showing: get the output ready to start a note at once.
  void open() {}

  /// The piano is hidden: let the output rest.
  void close() {}

  /// Get the notes [midis] ready, first to last (the keys in view).
  void prepare(Iterable<int> midis) {}

  /// Starts [midi] (again, if it's still ringing), with A4 at [a4] Hz.
  void play(int midi, {required int a4}) {}

  /// Lets [midi] go: it fades out like a damped string.
  void stop(int midi) {}

  /// Lets every note go except those in [keep].
  void stopAll({Set<int> keep = const {}}) {}

  void dispose() {}
}

/// Notes from rendered samples: each key press starts a fresh voice in
/// [output], so fast slides, repeats and chords all sound. A key pressed
/// before its sample is ready starts as soon as it is, if still held.
class SampledVoices extends PianoVoices {
  SampledVoices(this.output) {
    output.onReady = _ready;
  }

  final PianoOutput output;

  /// How long a let-go note takes to fade.
  static const release = Duration(milliseconds: 180);

  /// How long a re-struck note's old voice takes to fade.
  static const restrike = Duration(milliseconds: 40);

  /// A key whose sample arrives later than this after its press stays
  /// silent: by then the moment has passed.
  static const lateLimit = Duration(milliseconds: 250);

  final _sounding = <int, Object>{};
  final _waiting = <int, ({int a4, DateTime at})>{};

  /// Now, for [lateLimit] (replaced in tests).
  DateTime Function() clock = DateTime.now;

  @override
  void open() => output.open();

  @override
  void close() => output.close();

  @override
  void prepare(Iterable<int> midis) => output.prepare(midis);

  @override
  void play(int midi, {required int a4}) {
    final old = _sounding.remove(midi);
    if (old != null) output.release(old, restrike);
    if (!output.has(midi)) {
      _waiting[midi] = (a4: a4, at: clock());
      output.prepareNow(midi);
      return;
    }
    _start(midi, a4);
  }

  void _start(int midi, int a4) {
    final voice = output.start(midi, speed: a4 / 440);
    if (voice != null) _sounding[midi] = voice;
  }

  void _ready(int midi) {
    final w = _waiting.remove(midi);
    if (w == null || clock().difference(w.at) > lateLimit) return;
    _start(midi, w.a4);
  }

  @override
  void stop(int midi) {
    _waiting.remove(midi);
    final voice = _sounding.remove(midi);
    if (voice != null) output.release(voice, release);
  }

  @override
  void stopAll({Set<int> keep = const {}}) {
    _waiting.removeWhere((m, _) => !keep.contains(m));
    for (final midi in [..._sounding.keys]) {
      if (!keep.contains(midi)) stop(midi);
    }
  }

  @override
  void dispose() {
    _sounding.clear();
    _waiting.clear();
    output.dispose();
  }
}
