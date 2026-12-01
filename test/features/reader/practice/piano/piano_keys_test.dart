import 'dart:ui';

import 'package:encore_sheets/features/reader/practice/piano/piano_keys.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PianoKeys', () {
    test('white keys run A0 to C8', () {
      expect(PianoKeys.whiteMidi(0), 21);
      expect(PianoKeys.whiteMidi(2), 24); // C1
      expect(PianoKeys.whiteMidi(PianoKeys.whiteCount - 1), 108);
      expect(PianoKeys.whiteIndex(60), 23); // middle C
      for (var i = 0; i < PianoKeys.whiteCount; i++) {
        expect(PianoKeys.whiteIndex(PianoKeys.whiteMidi(i)), i);
      }
    });

    test('a black key sits on the edge of the white key above it', () {
      expect(PianoKeys.isBlack(61), isTrue);
      expect(PianoKeys.isBlack(64), isFalse);
      expect(PianoKeys.whiteIndex(61), PianoKeys.whiteIndex(62));
    });

    test('names the octave from middle C', () {
      expect(PianoKeys.name(60), 'C4');
      expect(PianoKeys.name(54), 'F#3');
      expect(PianoKeys.name(47), 'B2');
      expect(PianoKeys.name(21), 'A0');
    });

    test('tunes to A4', () {
      expect(PianoKeys.hz(69), 440);
      expect(PianoKeys.hz(81), closeTo(880, 1e-9));
      expect(PianoKeys.hz(60), closeTo(261.626, 1e-3));
      expect(PianoKeys.hz(69, a4: 442), 442);
      expect(PianoKeys.hz(57, a4: 415), closeTo(207.5, 1e-9));
    });
  });

  group('PianoLayout', () {
    // C4 at the left edge, 50px keys, 200 tall with black keys 120 deep.
    const layout = PianoLayout(
      keyWidth: 50,
      height: 200,
      blackDepth: 120,
      first: 23,
    );

    test('finds white keys anywhere below the black keys', () {
      expect(layout.keyAt(const Offset(10, 150)), 60);
      expect(layout.keyAt(const Offset(60, 150)), 62);
      expect(layout.keyAt(const Offset(149, 190)), 64);
    });

    test('finds black keys near the top', () {
      expect(layout.keyAt(const Offset(50, 40)), 61); // C#4
      expect(layout.keyAt(const Offset(64, 40)), 61);
      expect(layout.keyAt(const Offset(140, 40)), 64); // E-F: none
      expect(layout.keyAt(const Offset(200, 40)), 66); // F#4
      // Below the black key's depth, it's the white key under it.
      expect(layout.keyAt(const Offset(50, 130)), 62);
    });

    test('nothing off the keys', () {
      expect(layout.keyAt(const Offset(10, -1)), isNull);
      expect(layout.keyAt(const Offset(10, 201)), isNull);
      const low = PianoLayout(
        keyWidth: 50,
        height: 200,
        blackDepth: 120,
        first: 0,
      );
      expect(low.keyAt(const Offset(-5, 150)), isNull);
      expect(low.keyAt(const Offset(2, 40)), 21); // no black below A0
    });

    test('key outlines', () {
      expect(layout.keyRect(60), const Rect.fromLTWH(0, 0, 50, 200));
      expect(layout.keyRect(61), const Rect.fromLTWH(35, 0, 30, 120));
    });

    test('keeps the keyboard on the piano', () {
      expect(PianoLayout.clampFirst(-3, 10), 0);
      expect(PianoLayout.clampFirst(50, 10), 42);
      expect(PianoLayout.clampFirst(20, 10), 20);
      expect(PianoLayout.clampFirst(20, 60), 0);
    });
  });
}
