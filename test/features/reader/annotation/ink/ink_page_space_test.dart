import 'package:encore_sheets/features/reader/annotation/ink/ink_geometry.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_page_space.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _stroke(
  Offset from,
  Offset to, [
  List<Offset> more = const [],
  InkStyle style = InkStyle.plain,
]) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 4,
  points: [from, to, ...more],
  style: style,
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
    // Also hanging over its edge, or crossing it without a point there.
    for (final i in [
      _stroke(const Offset(-0.1, 0.5), const Offset(0.15, 0.5)),
      _stroke(const Offset(-0.4, 0.5), const Offset(1.4, 0.5)),
      // All around it, filled.
      _stroke(const Offset(-1, -1), const Offset(3, -1), const [
        Offset(-1, 3),
        Offset(-1, -1),
      ], const InkStyle(straight: true, fill: Color(0x44FF0000))),
    ]) {
      expect(inkOnPage([i], 0.7).single, same(i));
    }
  });

  test('a bent stroke with only its box on the page comes onto it', () {
    // An L around each corner, small and larger than the page.
    for (final size in [0.4, 0.9, 1.8]) {
      for (final (x, y) in const [(0, 0), (1, 0), (0, 1), (1, 1)]) {
        for (final fill in [null, const Color(0x44FF0000)]) {
          final corner = Offset(x - 0.02, y - 0.02) * 1.04;
          final (dx, dy) = (x == 0 ? size : -size, y == 0 ? size : -size);
          final bent = _stroke(corner + Offset(dx, 0), corner, [
            corner + Offset(0, dy),
            // Back along itself: a shape with next to nothing inside.
            if (fill != null) ...[corner, corner + Offset(dx, 0)],
          ], InkStyle(straight: true, fill: fill));
          final on = inkOnPage([bent], 0.7).single;
          expect(
            lineMeets(page, on.points),
            isTrue,
            reason: '$size at $corner: ${on.points}',
          );
          if (size < 1) expect(page.contains(on.points[1]), isTrue);
        }
      }
    }
  });

  test('a note whose empty part alone is on the page comes onto it', () {
    const note = InkItem(
      kind: InkKind.text,
      layer: 0,
      color: Color(0xFF111111),
      width: 18,
      points: [Offset(-0.3, 0.5)],
      text: 'p',
      style: InkStyle(boxWidth: 560),
    );
    final on = inkOnPage(const [note], 0.7).single;
    expect(on.points.single.dx, closeTo(0, 1e-6));
  });
}
