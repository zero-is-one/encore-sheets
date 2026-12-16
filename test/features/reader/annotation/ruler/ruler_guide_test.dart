import 'dart:math' as math;

import 'package:encore_sheets/features/reader/annotation/ruler/ruler_guide.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const half = RulerGuide.thickness / 2;

  RulerGuide level() => RulerGuide()..placeAt(const Offset(500, 500));

  group('starting near an edge', () {
    test('locks every point onto that edge', () {
      final r = level();
      // Just below the lower edge.
      final lock = RulerLock.start(r, const Offset(100, 500 + half + 10));
      expect(lock.onEdge, isTrue);
      expect(lock.apply(const Offset(300, 600)), const Offset(300, 500 + half));
      expect(lock.apply(const Offset(800, 520)), const Offset(800, 500 + half));
    });

    test('follows a turned ruler', () {
      final r = level()..turnTo(math.pi / 4);
      final p = r.across(const Offset(500, 500), -half - 5);
      final lock = RulerLock.start(r, p);
      expect(lock.onEdge, isTrue);
      final q = lock.apply(const Offset(900, 100));
      expect(r.offsetOf(q), closeTo(-half, 1e-9));
    });
  });

  group('starting in the open', () {
    test('points stop at the near edge instead of crossing', () {
      final r = level();
      final lock = RulerLock.start(r, const Offset(100, 300));
      expect(lock.onEdge, isFalse);
      // Away from the ruler: untouched.
      expect(lock.apply(const Offset(200, 250)), const Offset(200, 250));
      // Onto the ruler: held at the upper edge.
      expect(lock.apply(const Offset(200, 520)), const Offset(200, 500 - half));
    });
  });

  test('settles on level, 45° and upright when turned close to them', () {
    final r = level()..turnTo(math.pi / 4 + 0.02);
    expect(r.angle, math.pi / 4);
    // Turned clockwise on screen: it falls to the right.
    expect(r.degrees, -45);
    r.turnTo(math.pi - 0.01);
    expect(r.angle, 0);
    r.turnTo(0.3);
    expect(r.degrees, -17);
  });

  test("a wide stroke's ink, not its middle, meets the edge", () {
    final r = level();
    final along = RulerLock.start(r, const Offset(100, 500 - half - 5));
    expect(
      along.apply(const Offset(300, 480), reach: 6),
      const Offset(300, 500 - half - 6),
    );
    final open = RulerLock.start(r, const Offset(100, 700));
    expect(open.onEdge, isFalse);
    expect(
      open.apply(const Offset(200, 500 + half + 2), reach: 6),
      const Offset(200, 500 + half + 6),
    );
    expect(
      open.apply(const Offset(200, 500 + half + 8), reach: 6),
      const Offset(200, 500 + half + 8),
    );
  });
}
