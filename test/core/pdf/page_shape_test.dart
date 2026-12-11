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
