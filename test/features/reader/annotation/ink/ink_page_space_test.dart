import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_page_space.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _stroke(Offset from, Offset to) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 4,
  points: [from, to],
);

/// Ink let go off the page.
void main() {
  const page = Rect.fromLTWH(-1e-9, -1e-9, 1 + 2e-9, 1 + 2e-9);

  test('strokes past a corner all come back onto the page', () {
    // Around the bottom left corner, with nothing on the page itself.
    final on = inkOnPage([
      _stroke(const Offset(-0.3, 0.8), const Offset(-0.2, 0.8)),
      _stroke(const Offset(0.3, 1.1), const Offset(0.4, 1.1)),
    ], 0.7);
    for (final i in on) {
      final b = i.boundsOn(0.7);
      expect(page.contains(b.topLeft), isTrue, reason: '$b');
      expect(page.contains(b.bottomRight), isTrue, reason: '$b');
    }
    // Together.
    expect(
      on.last.points.first - on.first.points.first,
      within(distance: 1e-9, from: const Offset(0.6, 0.3)),
    );
  });

  test('of ink wider than the page, some stays on it', () {
    final on = inkOnPage([
      _stroke(const Offset(-0.4, 0.5), const Offset(-0.2, 0.5)),
      _stroke(const Offset(1.1, 0.5), const Offset(1.3, 0.5)),
    ], 0.7);
    expect(on.where((i) => page.overlaps(i.boundsOn(0.7))), isNotEmpty);
  });

  test('ink on the page is left where it is', () {
    final items = [_stroke(const Offset(0.1, 0.5), const Offset(0.2, 0.5))];
    expect(inkOnPage(items, 0.7), same(items));
  });
}
