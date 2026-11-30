import 'dart:math' as math;
import 'dart:typed_data';

/// Sample rate of every generated sound.
const sampleRate = 44100;

/// 16-bit mono PCM [samples] (−1…1) as a WAV file.
Uint8List wav(Float64List samples) {
  final data = samples.length * 2;
  final b = ByteData(44 + data);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  b.setUint32(4, 36 + data, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  b
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  b.setUint32(40, data, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    b.setInt16(
      44 + i * 2,
      (samples[i].clamp(-1.0, 1.0) * 32767).round(),
      Endian.little,
    );
  }
  return b.buffer.asUint8List();
}

/// One bar of metronome clicks at [bpm]: a higher click on the first of
/// [beats] beats. Looped, it keeps time without a timer's jitter.
Uint8List metronomeBar(int bpm, int beats) {
  final beat = (sampleRate * 60 / bpm).round();
  final s = Float64List(beat * beats);
  for (var b = 0; b < beats; b++) {
    final hz = b == 0 ? 1760.0 : 1320.0;
    final len = (sampleRate * 0.03).round();
    for (var i = 0; i < len && b * beat + i < s.length; i++) {
      final t = i / sampleRate;
      final env = math.exp(-t * 160);
      s[b * beat + i] = 0.8 * env * math.sin(2 * math.pi * hz * t);
    }
  }
  return wav(s);
}

/// A steady sine at [hz], a whole number of cycles long, to loop as a
/// reference tone or drone.
Uint8List sineLoop(double hz, {double seconds = 1}) {
  final cycles = (hz * seconds).round().clamp(1, 1 << 20);
  final n = (cycles * sampleRate / hz).round();
  final s = Float64List(n);
  for (var i = 0; i < n; i++) {
    s[i] = 0.45 * math.sin(2 * math.pi * cycles * i / n);
  }
  return wav(s);
}

/// A piano-like note at [hz]: a few harmonics with a quick attack and a
/// decay.
Uint8List pianoNote(double hz, {double seconds = 1.6}) {
  final n = (sampleRate * seconds).round();
  final s = Float64List(n);
  const harmonics = [1.0, 0.5, 0.25, 0.12, 0.06];
  for (var i = 0; i < n; i++) {
    final t = i / sampleRate;
    final env = (1 - math.exp(-t * 400)) * math.exp(-t * 2.6);
    var v = 0.0;
    for (final (k, a) in harmonics.indexed) {
      v += a * math.sin(2 * math.pi * hz * (k + 1) * t) * math.exp(-t * k);
    }
    s[i] = 0.35 * env * v;
  }
  return wav(s);
}

/// Frequency of MIDI note [midi] with A4 at [a4] Hz.
double midiHz(int midi, {double a4 = 440}) =>
    a4 * math.pow(2, (midi - 69) / 12).toDouble();
