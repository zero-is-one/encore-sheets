import 'package:encore_sheets/features/reader/score_view/page_turn_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('scrollTurnTarget with a Scroll step', () {
    double? turn(
      double offset,
      int dir,
      double step, {
      List<double> stops = const [],
    }) => scrollTurnTarget(
      offset: offset,
      viewport: 600,
      max: 3000,
      stops: stops,
      dir: dir,
      step: step,
    );

    test('moves the chosen share of a screen', () {
      expect(turn(0, 1, 0.25), 150);
      expect(turn(0, 1, 0.5), 300);
      expect(turn(0, 1, 1), 600);
      expect(turn(1000, -1, 0.5), 700);
    });

    test('the default step is today\'s', () {
      expect(turn(0, 1, scrollStepFraction, stops: [0, 1000]), 420);
      expect(turn(100, 1, scrollStepFraction, stops: [0, 500, 1000]), 500);
    });

    test('a small step takes a stop only a little past it', () {
      // A quarter step reaches a stop up to ~214 px away, not a screen.
      expect(turn(0, 1, 0.25, stops: [0, 200]), 200);
      expect(turn(0, 1, 0.25, stops: [0, 500]), 150);
    });

    test('a whole screen takes a stop within a screen', () {
      expect(turn(0, 1, 1, stops: [0, 550]), 550);
    });
  });

  group('lineTurnTarget', () {
    // Lines 100 px tall, 40 px apart, from 20 down to 3000.
    final lines = [
      for (var top = 20.0; top + 100 <= 3000; top += 140)
        (top: top, bottom: top + 100),
    ];
    double? turn(
      double offset,
      int dir, {
      List<({double top, double bottom})>? within,
    }) => lineTurnTarget(
      offset: offset,
      viewport: 600,
      max: 3000,
      lines: within ?? lines,
      dir: dir,
    );

    test('brings the line cut off at the bottom to the top', () {
      // The screen shows 0–600; the line at 580–680 is cut off.
      expect(turn(0, 1), 580 - lineTurnMargin);
    });

    test('never skips past the bottom of the screen', () {
      final sparse = [(top: 0.0, bottom: 100.0), (top: 900.0, bottom: 1000.0)];
      expect(turn(0, 1, within: sparse), 600);
    });

    test('goes to the end when every line left is on screen', () {
      expect(turn(2500, 1, within: [(top: 2600.0, bottom: 2700.0)]), 3000);
    });

    test('goes on a screen when the lines near it end', () {
      expect(turn(500, 1, within: [(top: 600.0, bottom: 700.0)]), 1100);
      expect(turn(500, 1, within: const []), 1100);
    });

    test('gives way to an ordinary step for a line taller than the screen', () {
      expect(turn(0, 1, within: [(top: 10.0, bottom: 900.0)]), isNull);
    });

    test('going back, whole lines fill the screen down to where it was', () {
      // From 1000: lines whose tops are at least 1000 - 600 + margin.
      final back = turn(1000, -1)!;
      expect(back, greaterThanOrEqualTo(1000 - 600));
      expect(back, lessThan(1000));
      expect(lines.any((l) => l.top - lineTurnMargin == back), isTrue);
    });

    test('going back keeps a line cut off at the top whole', () {
      // 1050 cuts the line at 1000–1100: it must end up on screen.
      final back = turn(1050, -1)!;
      expect(back + 600, greaterThanOrEqualTo(1100));
    });

    test('is null at either end', () {
      expect(turn(3000, 1), isNull);
      expect(turn(0, -1), isNull);
    });
  });
}
