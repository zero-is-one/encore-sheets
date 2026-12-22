import 'dart:io';
import 'dart:math' as math;

import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:encore_sheets/features/reader/practice/audio/piano_sampler.dart';
import 'package:encore_sheets/features/reader/practice/audio/wav.dart';
import 'package:flutter_test/flutter_test.dart';

/// The loudest sample of a 16-bit mono [wavBytes] (0…1), and when the
/// sound first passes 2% of full scale.
({double peak, Duration onset}) levels(Uint8List wavBytes) {
  final b = ByteData.sublistView(wavBytes, 44);
  var peak = 0;
  int? first;
  for (var i = 0; i < b.lengthInBytes ~/ 2; i++) {
    final v = b.getInt16(i * 2, Endian.little).abs();
    peak = math.max(peak, v);
    if (first == null && v > 0.02 * 32767) first = i;
  }
  return (
    peak: peak / 32767,
    onset: Duration(microseconds: ((first ?? -1) * 1e6 / sampleRate).round()),
  );
}

void main() {
  late Synthesizer synth;

  setUpAll(() {
    final bytes = File(pianoSoundFont).readAsBytesSync();
    synth = pianoSynth(ByteData.sublistView(bytes));
  });

  test('renders every key from the SoundFont, sounding at once', () {
    for (final midi in [21, 48, 60, 72, 96, 108]) {
      final note = renderPianoNote(synth, midi);
      final expected = (sampleRate * pianoNoteSeconds(midi)).round();
      expect(note.lengthInBytes, 44 + expected * 2, reason: 'midi $midi');
      final l = levels(note);
      expect(l.peak, inInclusiveRange(0.05, 1.0), reason: 'midi $midi');
      // The sample itself mustn't add to the delay.
      expect(l.onset, greaterThanOrEqualTo(Duration.zero));
      expect(l.onset.inMilliseconds, lessThan(10), reason: 'midi $midi');
    }
  });

  test('notes don\'t clip', () {
    for (var midi = 21; midi <= 108; midi += 7) {
      expect(levels(renderPianoNote(synth, midi)).peak, lessThan(1.0));
    }
  });

  test('a pressed key goes first, and the others still get ready', () {
    // Not started, so nothing leaves the queue.
    final s = PianoSampler(onNote: (_, _) {})
      ..want([60, 61, 62, 63])
      ..wantNow(62)
      ..wantNow(70);
    expect(s.waiting, [70, 62, 60, 61, 63]);
  });

  test('gets the keys in view ready from the middle out, then around', () {
    expect(pianoWarmOrder(60, 64, margin: 2), [
      62,
      61,
      63,
      60,
      64,
      59,
      65,
      58,
      66,
    ]);
    // Never past the keyboard's ends.
    expect(pianoWarmOrder(21, 22, margin: 3), [21, 22, 23, 24, 25]);
  });
}
