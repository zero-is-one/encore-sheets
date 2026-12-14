import 'package:encore_sheets/features/reader/score_view/scroll_pages.dart';
import 'package:encore_sheets/features/reader/score_view/scroll_run.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 100 wide, 10 apart. Piece 4: 100 + 200 tall (ends at 320). Piece 5:
  // one 50 tall page (ends at 60). Piece 7 (6 passed over): 100 (110).
  ScrollPages pages(List<double> aspects) =>
      ScrollPages(width: 100, aspects: aspects, gap: 10);
  final pieces = <RunPiece>[
    (index: 4, pages: pages(const [1, 0.5])),
    (index: 5, pages: pages(const [2])),
    (index: 7, pages: pages(const [1])),
  ];

  test('pieces follow one another from the anchor piece', () {
    final run = ScrollRun(pieces, anchor: 5);
    expect(run.tops, [-320, 0, 60]);
    expect(run.start, -320);
    expect(run.end, 170);
    expect(run.topOf(7), 60);
    expect(run.topOf(6), isNull);
    // Anchored on the first piece, the same pages sit lower down.
    final first = ScrollRun(pieces, anchor: 4);
    expect(first.tops, [0, 320, 380]);
  });

  test('the piece and page under an offset', () {
    final run = ScrollRun(pieces, anchor: 5);
    expect(run.locate(-400), (slot: 0, page: 0));
    expect(run.locate(-200), (slot: 0, page: 1));
    expect(run.locate(-1), (slot: 0, page: 1));
    expect(run.locate(0), (slot: 1, page: 0));
    expect(run.locate(65), (slot: 2, page: 0));
    expect(run.locate(1000), (slot: 2, page: 0));
    expect(run.pageTop(0, 1), -210);
    // Past a piece's last page: the next piece's top.
    expect(run.pageTop(0, 2), 0);
  });

  test('a place survives a new anchor', () {
    final run = ScrollRun(pieces, anchor: 5);
    final place = run.placeAt(-155);
    expect(place.index, 4);
    expect(place.page, 1);
    expect(ScrollRun(pieces, anchor: 4).yOf(place), 165);
    expect(ScrollRun(pieces.sublist(1), anchor: 5).yOf(place), isNull);
  });

  test('turns stop across the ends of pieces', () {
    final run = ScrollRun(pieces, anchor: 5);
    // On piece 4's last page: its pages, and piece 5's top.
    expect(run.nearbyStops(-100), [-320, -210, 0]);
    // On piece 5's only page: piece 4's last page and piece 7's top.
    expect(run.nearbyStops(10), [0, -210, 60]);
    // Splits, a quarter of the way down each page.
    expect(run.nearbyStops(70, splitOf: (_, _) => 0.25, splitShift: 5), [
      60,
      60 + 25 + 5,
      0,
      0 + 12.5 + 5,
    ]);
  });
}
