import 'dart:math' as math;
import 'dart:typed_data';

import 'package:encore_sheets/features/reader/practice/audio/pitch.dart';
import 'package:encore_sheets/features/reader/practice/audio/wav.dart';
import 'package:flutter_test/flutter_test.dart';

Float64List _tone(double hz, {int n = 4096}) => Float64List.fromList([
  for (var i = 0; i < n; i++)
    0.5 * math.sin(2 * math.pi * hz * i / 44100) +
        0.2 * math.sin(4 * math.pi * hz * i / 44100),
]);

void main() {
  test('finds the pitch of a tone with an overtone', () {
    for (final hz in [110.0, 196.0, 440.0, 880.0]) {
      expect(detectPitch(_tone(hz)), closeTo(hz, hz * 0.01));
    }
  });

  test('silence has no pitch', () {
    expect(detectPitch(Float64List(4096)), isNull);
  });

  test('notes and cents', () {
    final a = noteOf(440);
    expect((a.name, a.octave, a.cents), ('A', 4, 0));
    final sharp = noteOf(445);
    expect(sharp.name, 'A');
    expect(sharp.cents, closeTo(20, 1));
    expect(noteOf(261.63).name, 'C');
  });

  test('generated sounds are valid WAV files of the right length', () {
    final bar = metronomeBar(120, 4);
    expect(String.fromCharCodes(bar.sublist(0, 4)), 'RIFF');
    // Four half-second beats of 16-bit samples, plus the header.
    expect(bar.length, 44 + 4 * 22050 * 2);
    expect(midiHz(69), 440);
    expect(midiHz(81), closeTo(880, 0.01));
  });
}
