import 'package:encore_sheets/features/reader/score_view/page_turn_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  zoomedDragTests();
  group('scrollTurnTarget', () {
    double? turn(double offset, int dir, {List<double> stops = const []}) =>
        scrollTurnTarget(
          offset: offset,
          viewport: 600,
          max: 3000,
          stops: stops,
          dir: dir,
        );

    test('goes to the next page top when it is within a screen', () {
      expect(turn(100, 1, stops: [0, 500, 1000]), 500);
    });

    test('steps 70% of a screen when the next stop is further', () {
      expect(turn(0, 1, stops: [0, 1000]), 420);
    });

    test('goes back to the previous stop within a screen', () {
      expect(turn(900, -1, stops: [0, 500, 1000]), 500);
    });

    test('is null at either end', () {
      expect(turn(3000, 1), isNull);
      expect(turn(0, -1), isNull);
    });

    test('never passes the end', () {
      expect(turn(2900, 1), 3000);
    });
  });

  test('scrollStops adds split lines with half-page turns', () {
    expect(scrollStops(count: 2, pageHeight: 100, gap: 10), [0, 110]);
    expect(
      scrollStops(count: 2, pageHeight: 100, gap: 10, splitOf: (_) => 0.4),
      [0, 40, 110, 150],
    );
  });

  test('alternate spreads keep even pages on the left', () {
    expect(spreadPages(0, 5, alternate: true), [0, 1]);
    expect(spreadPages(1, 5, alternate: true), [2, 1]);
    expect(spreadPages(2, 5, alternate: true), [2, 3]);
    expect(spreadPages(1, 5, alternate: false), [1, 2]);
    expect(spreadPages(4, 5, alternate: false), [4]);
  });

  test('halfTurn goes through each half, then past the ends', () {
    expect(halfTurn(0, half: false, dir: 1, count: 2), (page: 0, half: true));
    expect(halfTurn(0, half: true, dir: 1, count: 2), (page: 1, half: false));
    expect(halfTurn(1, half: false, dir: 1, count: 2), isNull);
    expect(halfTurn(1, half: false, dir: -1, count: 2), (page: 0, half: true));
    expect(halfTurn(0, half: true, dir: -1, count: 2), (page: 0, half: false));
    expect(halfTurn(0, half: false, dir: -1, count: 2), isNull);
  });
}

void zoomedDragTests() {
  group('dragAxis', () {
    test('undecided until the finger has gone the slop', () {
      expect(dragAxis(const Offset(5, 5)), DragAxis.undecided);
    });

    test('more across than up or down is sideways', () {
      expect(dragAxis(const Offset(-12, 4)), DragAxis.sideways);
      expect(dragAxis(const Offset(12, -11)), DragAxis.sideways);
    });

    test('up, down or an even diagonal is vertical', () {
      expect(dragAxis(const Offset(2, 12)), DragAxis.vertical);
      expect(dragAxis(const Offset(10, -10)), DragAxis.vertical);
    });

    test('a ratio asks for a clearer sideways drag', () {
      expect(dragAxis(const Offset(15, 10), ratio: 2), DragAxis.vertical);
      expect(dragAxis(const Offset(25, 10), ratio: 2), DragAxis.sideways);
    });
  });

  group('clampPanY', () {
    // A 1000 px tall screen zoomed to twice: the page is 2000 px tall.
    double clamp(double y) => clampPanY(y, viewport: 1000, scale: 2);

    test('pans freely between the page top and bottom', () {
      expect(clamp(-400), -400);
    });

    test('stops at the page top and bottom', () {
      expect(clamp(50), 0);
      expect(clamp(-1500), -1000);
    });

    test('a page no taller than the screen stays put', () {
      expect(clampPanY(-30, viewport: 1000, scale: 1), 0);
    });
  });

  group('zoomedFlingTurn', () {
    test('a quick swipe far enough across turns', () {
      expect(zoomedFlingTurn(-140, -200), 1);
      expect(zoomedFlingTurn(140, 200), -1);
    });

    test('too short or too slow falls back to the usual rules', () {
      expect(zoomedFlingTurn(-100, -2000), 0);
      expect(zoomedFlingTurn(-200, -100), 0);
    });

    test('let go moving back the other way: no turn', () {
      expect(zoomedFlingTurn(-200, 300), 0);
    });
  });

  test('zoomed in, a drag must be twice as far across to swipe', () {
    expect(
      dragAxis(const Offset(15, 10), ratio: zoomedSwipeRatio),
      DragAxis.vertical,
    );
    expect(
      dragAxis(const Offset(25, 10), ratio: zoomedSwipeRatio),
      DragAxis.sideways,
    );
  });

  group('fastSwipeTurn', () {
    test('only a very fast, clearly sideways swipe turns', () {
      expect(fastSwipeTurn(const Offset(-200, 10), -6000), 1);
      expect(fastSwipeTurn(const Offset(200, -10), 6000), -1);
    });

    test('an ordinary swipe or stroke does not', () {
      expect(fastSwipeTurn(const Offset(-200, 10), -3000), 0);
      // Too short, too diagonal, or let go moving back.
      expect(fastSwipeTurn(const Offset(-80, 0), -8000), 0);
      expect(fastSwipeTurn(const Offset(-200, 150), -8000), 0);
      expect(fastSwipeTurn(const Offset(-200, 0), 8000), 0);
    });
  });
}
