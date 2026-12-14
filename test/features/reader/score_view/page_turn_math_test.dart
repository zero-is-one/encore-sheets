import 'package:encore_sheets/features/reader/score_view/page_turn_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Fit width keeps both edges visible until pinched in', () {
    double pan(double x, double scale) =>
        clampWidthPan(x, viewport: 1000, paperWidth: 500, scale: scale);
    expect(pan(-800, 2), -500);
    expect(pan(-100, 2), -500);
    expect(pan(-200, 1.5), -250);
    expect(pan(-1500, 3), -1250);
    expect(pan(-1000, 3), -1000);
    expect(pan(0, 3), -750);
  });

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

    test('goes back above 0 to the page hung over the first', () {
      double? back(double offset) => scrollTurnTarget(
        offset: offset,
        viewport: 600,
        min: -800,
        max: 3000,
        stops: const [-800, 0, 500],
        dir: -1,
      );
      expect(back(0), -420);
      expect(back(-420), -800);
      expect(back(-800), isNull);
    });
  });

  test('rapid button turns are capped and a forward flick settles faster', () {
    expect(slideSettleDuration(distance: 2, button: true).inMilliseconds, 140);
    // A whole-page button, pedal or key turn is quick: about 120 ms.
    expect(
      slideSettleDuration(distance: 1, button: true).inMilliseconds,
      inInclusiveRange(110, 130),
    );
    final released = slideSettleDuration(distance: 0.7, button: false);
    final flung = slideSettleDuration(
      distance: 0.7,
      button: false,
      speedTowardTarget: 8,
    );
    expect(flung, lessThan(released));
  });

  test('alternate spreads keep even pages on the left', () {
    expect(spreadPages(0, 5, alternate: true), [0, 1]);
    expect(spreadPages(1, 5, alternate: true), [2, 1]);
    expect(spreadPages(2, 5, alternate: true), [2, 3]);
    expect(spreadPages(1, 5, alternate: false), [1, 2]);
    expect(spreadPages(4, 5, alternate: false), [4]);
  });

  test('a last page alone keeps an empty slot beside it', () {
    expect(spreadBlankAt(4, 5, alternate: false), 1);
    expect(spreadBlankAt(4, 5, alternate: true), 1);
    expect(spreadBlankAt(3, 4, alternate: true), 0);
    expect(spreadBlankAt(2, 4, alternate: false), isNull);
    expect(spreadBlankAt(0, 1, alternate: false), isNull);
  });

  test('into the next piece, the last page keeps its side', () {
    // 4 pages: the last (3) is on the right, so the next piece's first
    // page takes the left; 5 pages: the last (4) is on the left.
    expect(incomingOnLeft(3), isTrue);
    expect(incomingOnLeft(4), isFalse);
  });

  test('halfTurn goes through each half, then past the ends', () {
    expect(halfTurn(0, half: false, dir: 1, count: 2), (page: 0, half: true));
    expect(halfTurn(0, half: true, dir: 1, count: 2), (page: 1, half: false));
    expect(halfTurn(1, half: false, dir: 1, count: 2), isNull);
    expect(halfTurn(1, half: false, dir: -1, count: 2), (page: 0, half: true));
    expect(halfTurn(0, half: true, dir: -1, count: 2), (page: 0, half: false));
    expect(halfTurn(0, half: false, dir: -1, count: 2), isNull);
  });

  test('halfTurn turns a page with no stop whole', () {
    bool stops(int p) => p != 1;
    // On through page 1 without its half.
    expect(halfTurn(1, half: false, dir: 1, count: 3, stopsAt: stops), (
      page: 2,
      half: false,
    ));
    // Back onto page 1: its top, not its half.
    expect(halfTurn(2, half: false, dir: -1, count: 3, stopsAt: stops), (
      page: 1,
      half: false,
    ));
    // Other pages still stop.
    expect(halfTurn(0, half: false, dir: 1, count: 3, stopsAt: stops), (
      page: 0,
      half: true,
    ));
    expect(halfTurn(2, half: false, dir: 1, count: 3, stopsAt: stops), isNull);
  });

  test('halfTurn stops half-way into the next piece', () {
    // The last page shows the next piece's top, then turns past the end.
    expect(halfTurn(1, half: false, dir: 1, count: 2, nextPiece: true), (
      page: 1,
      half: true,
    ));
    expect(halfTurn(1, half: true, dir: 1, count: 2, nextPiece: true), isNull);
    // Back from there: this page whole again.
    expect(halfTurn(1, half: true, dir: -1, count: 2, nextPiece: true), (
      page: 1,
      half: false,
    ));
    // A one-page score stops too.
    expect(halfTurn(0, half: false, dir: 1, count: 1, nextPiece: true), (
      page: 0,
      half: true,
    ));
    // A last page set to turn whole goes straight on.
    expect(
      halfTurn(
        1,
        half: false,
        dir: 1,
        count: 2,
        nextPiece: true,
        stopsAt: (p) => p != 1,
      ),
      isNull,
    );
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

    test(
      'a zoomed diagonal stays undecided until its direction is clearer',
      () {
        expect(dragAxis(const Offset(9, 5), ratio: 2), DragAxis.undecided);
        expect(dragAxis(const Offset(15, 10), ratio: 2), DragAxis.undecided);
        expect(dragAxis(const Offset(25, 10), ratio: 2), DragAxis.sideways);
        expect(dragAxis(const Offset(12, 25), ratio: 2), DragAxis.vertical);
        expect(dragAxis(const Offset(24, 14), ratio: 2), DragAxis.vertical);
      },
    );
  });

  group('clampPanY', () {
    // A 900 px sheet with a 50 px margin, zoomed to twice its size.
    double clamp(double y) => clampPanY(
      y,
      viewport: 1000,
      scale: 2,
      paperTop: 50,
      paperHeight: 900,
      currentY: -400,
    );

    test('pans freely between the page top and bottom', () {
      expect(clamp(-400), -400);
    });

    test('stops at the page top and bottom', () {
      expect(clamp(50), -100);
      expect(clamp(-1500), -900);
    });

    test('a page no taller than the screen stays put', () {
      expect(
        clampPanY(
          -120,
          viewport: 1000,
          scale: 1.1,
          paperTop: 75,
          paperHeight: 850,
          currentY: -50,
        ),
        -50,
      );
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
