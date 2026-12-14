import 'package:encore_sheets/features/reader/score_view/scroll_pages.dart';
import 'package:encore_sheets/features/reader/score_view/spread_row.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 100 wide: a square page (100 tall), a tall one (200), a wide one (50).
  final pages = ScrollPages(width: 100, aspects: const [1, 0.5, 2], gap: 10);

  test('each page is as tall as its own shape needs', () {
    expect(pages.heights, [100, 200, 50]);
    expect(pages.tops, [0, 110, 320]);
    expect(pages.end, 380);
    expect(pages.topOf(2), 320);
    expect(pages.topOf(3), 380);
  });

  test('the page under an offset', () {
    expect(pages.pageAt(-5), 0);
    expect(pages.pageAt(109), 0);
    expect(pages.pageAt(110), 1);
    expect(pages.pageAt(330), 2);
    expect(pages.pageAt(9999), 2);
  });

  test('a place in the music survives a new width', () {
    final a = pages.anchorAt(110 + 105);
    expect(a.page, 1);
    final wider = ScrollPages(width: 200, aspects: const [1, 0.5, 2], gap: 10);
    expect(wider.yOf(a), closeTo(210 + 0.5 * 410, 1e-9));
  });

  test('turn stops are the nearby pages and their split lines', () {
    expect(pages.nearbyStops(0), [0, 110]);
    final visited = <int>[];
    expect(
      pages.nearbyStops(
        330,
        splitOf: (p) {
          visited.add(p);
          return 0.5;
        },
      ),
      [110, 210, 320, 345],
    );
    expect(visited, [1, 2]);
  });

  test('a page with no stop has no split stop; splits can shift down', () {
    expect(pages.nearbyStops(330, splitOf: (p) => p == 1 ? null : 0.5), [
      110,
      320,
      345,
    ]);
    expect(pages.nearbyStops(0, splitOf: (_) => 0.5, splitShift: 60), [
      0,
      110,
      110,
      270,
    ]);
  });

  test('pages side by side share a height, as large as fits', () {
    // A4-ish and landscape beside it, 20 apart in 520 × 400.
    expect(spreadHeight(const [0.5, 2], const Size(520, 400), 20), 200);
    // Limited by the height.
    expect(spreadHeight(const [0.5, 0.5], const Size(1000, 300), 20), 300);
    expect(spreadHeight(const [], const Size(100, 100), 20), 0);
  });
}
