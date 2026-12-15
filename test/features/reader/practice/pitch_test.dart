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
    // From a cello's C2 to a flute's C7, within a cent.
    for (final hz in [65.41, 110.0, 196.0, 440.0, 880.0, 2093.0]) {
      final pitch = PitchFrame(_tone(hz)).pitch(0.15)!;
      expect(pitch.hz, closeTo(hz, hz * 0.0006));
      expect(pitch.unclear, lessThan(0.05));
    }
  });

  test('silence has no pitch', () {
    final silence = PitchFrame(Float64List(4096));
    expect(silence.pitch(0.15), isNull);
    expect((silence.power, silence.noisiness), (0, 1));
  });

  test('looks for a pitch near another', () {
    final frame = PitchFrame(_tone(440));
    expect(frame.pitchNear(450, 0.15)!.hz, closeTo(440, 0.3));
    expect(frame.pitchNear(500, 0.15), isNull);
  });

  test("a microphone's constant offset is not sound", () {
    final offset = Float64List(4096)..fillRange(0, 4096, 0.2);
    expect(PitchFrame(offset).power, closeTo(0, 1e-12));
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
    final click = metronomeClick(accent: true);
    expect(String.fromCharCodes(click.sublist(0, 4)), 'RIFF');
    // 30 ms of 16-bit samples, plus the header.
    expect(click.length, 44 + 1323 * 2);
    expect(midiHz(69), 440);
    expect(midiHz(81), closeTo(880, 0.01));
  });
}
