import 'package:encore_sheets/features/reader/seek/page_grid_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fits as many thumbnails across as the width allows', () {
    // 4 cells of 120 and 3 gaps of 12 make 516.
    expect(PageGridLayout(width: 516, count: 10).columns, 4);
    expect(PageGridLayout(width: 515, count: 10).columns, 3);
    // Never fewer than two.
    expect(PageGridLayout(width: 100, count: 10).columns, 2);
  });

  test('one score: rows without titles', () {
    final g = PageGridLayout(width: 516, count: 10);
    expect(g.titled, isFalse);
    expect(g.offsetOf(0), 0);
    expect(g.offsetOf(3), 0);
    expect(g.offsetOf(4), g.rowHeight + PageGridLayout.spacing);
    expect(g.offsetOf(9), 2 * (g.rowHeight + PageGridLayout.spacing));
  });

  test('a setlist: each piece starts a new titled run of rows', () {
    final g = PageGridLayout(
      width: 516,
      count: 9,
      sections: const [(start: 0, title: 'A'), (start: 5, title: 'B')],
    );
    expect(g.titled, isTrue);
    expect(g.rangeOf(0), (start: 0, end: 5));
    expect(g.rangeOf(1), (start: 5, end: 9));
    const header = PageGridLayout.headerHeight;
    const gap = PageGridLayout.spacing;
    expect(g.offsetOf(0), header);
    // Piece A: 5 pages, two rows, then the gap after the section.
    final a = header + 2 * g.rowHeight + gap + gap;
    expect(g.offsetOf(5), a + header);
    expect(g.offsetOf(8), a + header);
  });
}
