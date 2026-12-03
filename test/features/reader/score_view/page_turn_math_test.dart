import 'package:encore_sheets/features/reader/score_view/page_turn_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  zoomedSwipeTests();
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

void zoomedSwipeTests() {
  int turn(
    double dx, {
    double dy = 0,
    double speed = 0,
    bool left = false,
    bool right = false,
    bool performing = false,
  }) => zoomedSwipeTurn(
    movedX: dx,
    movedY: dy,
    speed: speed,
    atLeft: left,
    atRight: right,
    performing: performing,
  );

  group('zoomedSwipeTurn', () {
    test('in the middle of the page a drag only pans', () {
      expect(turn(-200), 0);
      expect(turn(200), 0);
    });

    test('at the edge a swipe that way turns', () {
      expect(turn(-200, right: true), 1);
      expect(turn(200, left: true), -1);
      // The other way from the edge it pans.
      expect(turn(200, right: true), 0);
    });

    test('a hard flick turns from anywhere, a slow one pans', () {
      expect(turn(-80, speed: -2000), 1);
      expect(turn(80, speed: 2000), -1);
      expect(turn(-80, speed: -800), 0);
      // Flung back the other way at the end: no turn.
      expect(turn(-80, speed: 2000), 0);
    });

    test('up, down or short drags never turn', () {
      expect(turn(-60, dy: 300, right: true), 0);
      expect(turn(-20, right: true, speed: -3000), 0);
    });

    test('performing, any sideways swipe turns', () {
      expect(turn(-200, performing: true), 1);
    });
  });
}
