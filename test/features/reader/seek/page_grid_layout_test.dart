import 'package:encore_sheets/features/reader/seek/page_grid_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fits as many thumbnails across as the width allows', () {
    // 4 cells of 120 and 3 gaps of 12 make 516.
    expect(PageGridLayout(width: 516).columns, 4);
    expect(PageGridLayout(width: 515).columns, 3);
    // Never fewer than two.
    expect(PageGridLayout(width: 100).columns, 2);
  });

  test('one score: pages are numbered, without titles', () {
    final g = PageGridLayout(width: 516);
    expect(g.offsetOf(0), 0);
    expect(g.offsetOf(3), 0);
    expect(g.offsetOf(4), g.rowHeight + PageGridLayout.spacing);
    expect(g.offsetOf(9), 2 * (g.rowHeight + PageGridLayout.spacing));
    expect(g.labelOf(0), (number: 1, title: null));
    expect(g.labelOf(9), (number: 10, title: null));
  });

  test('a setlist: pieces share rows, titled on their first page', () {
    final g = PageGridLayout(
      width: 516,
      sections: const [
        (start: 0, title: 'A'),
        (start: 1, title: 'B'),
        (start: 4, title: 'C'),
      ],
    );
    expect(g.labelOf(0), (number: 1, title: 'A'));
    expect(g.labelOf(1), (number: 1, title: 'B'));
    expect(g.labelOf(3), (number: 3, title: null));
    expect(g.labelOf(4), (number: 1, title: 'C'));
    expect(g.labelOf(6), (number: 3, title: null));
    expect(g.offsetOf(3), 0);
    expect(g.offsetOf(4), g.rowHeight + PageGridLayout.spacing);
  });

  test('larger text gets a taller label', () {
    final normal = PageGridLayout(width: 516);
    final large = PageGridLayout(width: 516, textScale: 1.5);
    expect(large.labelHeight, normal.labelHeight * 1.5);
  });
}
