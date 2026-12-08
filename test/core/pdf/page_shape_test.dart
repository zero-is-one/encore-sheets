import 'dart:ui';

import 'package:encore_sheets/core/pdf/page_shape.dart';
import 'package:flutter_test/flutter_test.dart';

const a4 = 210 / 297;
const landscape = 11 / 8.5;

void main() {
  test('prefetch and display size the full sheet behind a crop', () {
    const shown = Size(300, 200);
    expect(wholePageSize(shown, null), shown);
    expect(
      wholePageSize(shown, const Rect.fromLTRB(0.25, 0.5, 0.75, 0.75)),
      const Size(600, 800),
    );
  });

  group('SheetToPage', () {
    test('a Letter page is unchanged', () {
      final t = SheetToPage(letterAspect);
      expect(t.isIdentity, isTrue);
      expect(t.point(const Offset(0.3, 0.7)), const Offset(0.3, 0.7));
    });

    test('an A4 page had paper either side: x moves out, y stays', () {
      final t = SheetToPage(a4);
      const k = a4 / letterAspect;
      const left = (1 - k) / 2;
      // The page's left and right edges in the old box become 0 and 1.
      expect(t.x(left), closeTo(0, 1e-12));
      expect(t.x(1 - left), closeTo(1, 1e-12));
      expect(t.x(0.5), closeTo(0.5, 1e-12));
      expect(t.y(0.25), 0.25);
      // Widths were measured on the box: the page is narrower.
      expect(t.width(10), closeTo(10 / k, 1e-9));
    });

    test('a landscape page had paper above and below: y moves out', () {
      final t = SheetToPage(landscape);
      const k = letterAspect / landscape;
      const top = (1 - k) / 2;
      expect(t.y(top), closeTo(0, 1e-12));
      expect(t.y(1 - top), closeTo(1, 1e-12));
      expect(t.x(0.2), 0.2);
      expect(t.width(10), 10);
      // Ink on the blank paper above the page lands off it.
      expect(t.y(0.05), lessThan(0));
    });
  });

  test('a cropped page shows at the crop\'s shape', () {
    expect(shownAspect(1, null), 1);
    expect(shownAspect(1, const Rect.fromLTRB(0, 0, 1, 0.5)), 2);
    expect(
      shownAspect(a4, const Rect.fromLTRB(0.1, 0, 0.9, 1)),
      closeTo(a4 * 0.8, 1e-12),
    );
  });

  test('a crop is kept on the page and not vanishingly small', () {
    expect(cropBox(null), const Rect.fromLTRB(0, 0, 1, 1));
    final c = cropBox(const Rect.fromLTRB(-0.2, 0.5, 1.3, 0.5));
    expect(c.left, 0);
    expect(c.right, 1);
    expect(c.height, closeTo(0.05, 1e-12));
  });
}
