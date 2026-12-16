import 'dart:math' as math;

import 'package:encore_sheets/features/reader/annotation/ruler/ruler_guide.dart';
import 'package:flutter_test/flutter_test.dart';

double _rad(double degrees) => degrees * math.pi / 180;

void main() {
  group('angle readout (−89 to 90, positive rising to the right)', () {
    // Turns are clockwise on screen, as Flutter's rotations are.
    final shown = <double, int>{
      0.0: 0,
      45.0: -45,
      90.0: 90,
      135.0: 45,
      180.0: 0,
      225.0: -45,
      270.0: 90,
      315.0: 45,
      // Near the flip at upright: a degree either side of it.
      87.0: -87,
      93.0: 87,
      267.0: -87,
      273.0: 87,
      // Near level, from either side, including past a half turn.
      3.0: -3,
      177.0: 3,
      183.0: -3,
      357.0: 3,
      -3.0: 3,
    };
    for (final MapEntry(key: turn, value: label) in shown.entries) {
      test('turned $turn° reads $label°', () {
        final r = RulerGuide()..turnTo(_rad(turn));
        expect(r.degrees, label);
      });
    }
  });

  group('angle label', () {
    for (final turn in [0.0, 45, 87, 90, 93, 135, 177, 180, 225, 270, 315]) {
      test('reads upright with the ruler turned $turn°', () {
        final r = RulerGuide()..turnTo(_rad(turn.toDouble()));
        // The band's turn plus the label's own: none left on screen.
        expect(r.angle + RulerGuide.labelTurn(r.angle), closeTo(0, 1e-12));
      });
    }
  });

  group('dragging', () {
    test('moves by how far the fingers moved on screen', () {
      final r = RulerGuide()..placeAt(const Offset(500, 500));
      final d = RulerDrag(r)..start(const Offset(100, 100), 1);
      d.update(const Offset(100, 60), 1);
      expect(r.centre, const Offset(500, 460));
      d.update(const Offset(130, 50), 1);
      expect(r.centre, const Offset(530, 450));
    });

    test('skips the jump when a finger lands or lifts', () {
      final r = RulerGuide()..placeAt(const Offset(500, 500));
      final d = RulerDrag(r)..start(const Offset(100, 100), 1);
      // A second finger at (200, 100) moves the middle to (150, 100).
      d.update(const Offset(150, 100), 2);
      expect(r.centre, const Offset(500, 500));
      d.update(const Offset(150, 80), 2);
      expect(r.centre, const Offset(500, 480));
      // It lifts: the middle jumps back to the first finger.
      d.update(const Offset(100, 80), 1);
      expect(r.centre, const Offset(500, 480));
      d.update(const Offset(100, 90), 1);
      expect(r.centre, const Offset(500, 490));
    });

    test('turns about the fingers, settling and past half a turn too', () {
      final r = RulerGuide()..placeAt(const Offset(500, 500));
      const focal = Offset(800, 510);
      final d = RulerDrag(r)..start(focal, 2);
      for (final turn in <double>[10, 44, 46, 100, 179, 190, -20]) {
        d.update(focal, 2, rotation: _rad(turn));
        // Still as far from the middle line and the middle.
        expect(r.offsetOf(focal).abs(), closeTo(10, 1e-6), reason: '$turn');
        expect(
          (r.centre! - focal).distance,
          closeTo(const Offset(300, 10).distance, 1e-6),
          reason: '$turn',
        );
      }
      d.update(focal, 2);
      expect((r.centre! - const Offset(500, 500)).distance, lessThan(1e-6));
    });
  });
}
