import 'dart:math' as math;
import 'dart:typed_data';

/// The fundamental frequency of [samples] (−1…1, at [rate] Hz) by the YIN
/// method, or null when there's no clear pitch (silence, noise). Looks
/// between 40 Hz and 2 kHz.
double? detectPitch(Float64List samples, {int rate = 44100}) {
  final n = samples.length;
  var energy = 0.0;
  for (final s in samples) {
    energy += s * s;
  }
  if (energy / n < 1e-5) return null; // too quiet
  final maxLag = (rate / 40).floor().clamp(2, n ~/ 2);
  final minLag = (rate / 2000).floor().clamp(1, maxLag - 1);
  final d = Float64List(maxLag + 1);
  for (var lag = 1; lag <= maxLag; lag++) {
    var sum = 0.0;
    for (var i = 0; i < n - maxLag; i++) {
      final diff = samples[i] - samples[i + lag];
      sum += diff * diff;
    }
    d[lag] = sum;
  }
  // Cumulative mean normalised difference.
  final cmnd = Float64List(maxLag + 1)..[0] = 1;
  var running = 0.0;
  for (var lag = 1; lag <= maxLag; lag++) {
    running += d[lag];
    cmnd[lag] = running == 0 ? 1 : d[lag] * lag / running;
  }
  const threshold = 0.15;
  int? best;
  for (var lag = minLag; lag <= maxLag; lag++) {
    if (cmnd[lag] < threshold) {
      while (lag + 1 <= maxLag && cmnd[lag + 1] < cmnd[lag]) {
        lag++;
      }
      best = lag;
      break;
    }
  }
  if (best == null) return null;
  // Parabolic interpolation around the dip.
  var lag = best.toDouble();
  if (best > 1 && best < maxLag) {
    final a = cmnd[best - 1], b = cmnd[best], c = cmnd[best + 1];
    final denom = a - 2 * b + c;
    if (denom.abs() > 1e-12) lag += (a - c) / (2 * denom);
  }
  return rate / lag;
}

/// The twelve notes as the app names them, from C.
const noteNames = [
  'C', 'C♯', 'D', 'E♭', 'E', 'F', 'F♯', 'G', 'A♭', 'A', 'B♭', 'B', //
];

/// [midi] with its octave: 60 is "C4".
String noteWithOctave(int midi) => '${noteNames[midi % 12]}${midi ~/ 12 - 1}';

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
