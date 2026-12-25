import 'dart:math' as math;
import 'dart:typed_data';

/// A pitch found in a [PitchFrame]: how fast it repeats, and how much of
/// the sound doesn't (0 for a pure tone, around 1 for noise).
typedef Pitch = ({double hz, double unclear});

/// One short stretch of sound ([samples], −1…1, at [rate] Hz), compared
/// with itself at every delay by the YIN method. Looks for pitches between
/// [lowest] and [highest]. Says nothing about whether the sound is loud or
/// clear enough to be a note: that's for `NoteGate`.
class PitchFrame {
  PitchFrame(Float64List samples, {this.rate = 44100}) {
    final n = samples.length;
    // Without the mean, as a microphone's constant offset isn't sound.
    var mean = 0.0;
    for (final s in samples) {
      mean += s;
    }
    mean /= n;
    var energy = 0.0;
    for (final s in samples) {
      energy += (s - mean) * (s - mean);
    }
    power = energy / n;

    final maxLag = (rate / lowest).floor().clamp(2, n ~/ 2);
    _minLag = (rate / highest).floor().clamp(1, maxLag - 1);
    _difference = Float64List(maxLag + 1);
    // Cumulative mean normalized difference.
    _unclear = Float64List(maxLag + 1)..[0] = 1;
    var running = 0.0;
    for (var lag = 1; lag <= maxLag; lag++) {
      var sum = 0.0;
      for (var i = 0; i < n - maxLag; i++) {
        final diff = samples[i] - samples[i + lag];
        sum += diff * diff;
      }
      _difference[lag] = sum;
      running += sum;
      _unclear[lag] = running == 0 ? 1 : sum * lag / running;
    }
  }

  static const lowest = 40, highest = 3000;

  final int rate;

  /// Mean square of the samples (1e-5 is −50 dB).
  late final double power;

  late final int _minLag;
  late final Float64List _difference;
  late final Float64List _unclear;

  /// How much of the sound is noise, 0…1: what's left at the delay where
  /// it repeats best.
  late final double noisiness = _unclear.skip(_minLag).reduce(math.min);

  /// The sound's pitch, if it repeats with less than [maxUnclear] left
  /// over; null for silence and noise.
  Pitch? pitch(double maxUnclear) {
    final end = _unclear.length - 1;
    for (var lag = _minLag; lag < end; lag++) {
      if (_unclear[lag] >= maxUnclear) continue;
      while (lag < end && _unclear[lag + 1] < _unclear[lag]) {
        lag++;
      }
      // Still falling at the end: a rumble below the lowest pitch.
      return lag == end ? null : _at(lag);
    }
    return null;
  }

  /// The pitch within a semitone of [hz], if the sound repeats there with
  /// less than [maxUnclear] left over.
  Pitch? pitchNear(double hz, double maxUnclear) {
    final from = math.max(_minLag, (rate / hz / semitone).floor());
    final to = math.min(_unclear.length - 2, (rate / hz * semitone).ceil());
    int? best;
    for (var lag = from; lag <= to; lag++) {
      if (best == null || _unclear[lag] < _unclear[best]) best = lag;
    }
    if (best == null || _unclear[best] >= maxUnclear) return null;
    // Lowest at the edge: a dip that belongs to another pitch.
    if (_unclear[best - 1] < _unclear[best] ||
        _unclear[best + 1] < _unclear[best]) {
      return null;
    }
    return _at(best);
  }

  /// The pitch at the dip at [best], between samples by a parabola.
  Pitch _at(int best) {
    var lag = best.toDouble();
    if (best > 1 && best < _difference.length - 1) {
      final a = _difference[best - 1];
      final b = _difference[best];
      final c = _difference[best + 1];
      final bend = a - 2 * b + c;
      if (bend > 1e-12) lag += ((a - c) / (2 * bend)).clamp(-1, 1);
    }
    return (hz: rate / lag, unclear: _unclear[best]);
  }
}

/// The ratio between two pitches a semitone apart.
final double semitone = math.pow(2, 1 / 12).toDouble();

/// The twelve notes as the app names them, from C.
const noteNames = [
  'C', 'C♯', 'D', 'E♭', 'E', 'F', 'F♯', 'G', 'A♭', 'A', 'B♭', 'B', //
];

/// [midi] with its octave: 60 is "C4".
String noteWithOctave(int midi) => '${noteNames[midi % 12]}${midi ~/ 12 - 1}';

/// The fifth above [midi] with its octave: "E5" for 69 (A4). Above C♯ it's
/// G♯, a fifth on paper too, not the A♭ of [noteNames].
String fifthAbove(int midi) =>
    midi % 12 == 1 ? 'G♯${midi ~/ 12 - 1}' : noteWithOctave(midi + 7);

/// The note nearest [hz] (with A4 at [a4]), its MIDI number, and how far
/// off it is, in cents (−50…50).
({String name, int octave, int midi, int cents}) noteOf(
  double hz, {
  double a4 = 440,
}) {
  final midi = 69 + 12 * math.log(hz / a4) / math.ln2;
  final nearest = midi.round();
  return (
    name: noteNames[nearest % 12],
    octave: nearest ~/ 12 - 1,
    midi: nearest,
    cents: ((midi - nearest) * 100).round(),
  );
}

/// 16-bit little-endian PCM [bytes] as samples (−1…1).
Float64List pcm16(Uint8List bytes) {
  final b = ByteData.sublistView(bytes);
  final out = Float64List(bytes.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = b.getInt16(i * 2, Endian.little) / 32768;
  }
  return out;
}

/// The MIDI number of [note] as typed: "A4", "F#3", "B♭4" or "bb4". Null
/// when it isn't one.
int? midiOfNote(String note) {
  final m = RegExp(r'^([A-Ga-g])([#♯b♭]?)\s*(\d)$').firstMatch(note.trim());
  if (m == null) return null;
  const steps = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
  final accidental = switch (m[2]) {
    '#' || '♯' => 1,
    'b' || '♭' => -1,
    _ => 0,
  };
  return 12 * (int.parse(m[3]!) + 1) + steps[m[1]!.toUpperCase()]! + accidental;
}
