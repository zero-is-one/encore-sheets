import 'dart:ui';

import 'package:encore_sheets/core/pdf/page_shape.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_erase.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _line(List<Offset> points, {InkKind kind = InkKind.pen}) => InkItem(
  kind: kind,
  layer: 0,
  color: const Color(0xFF000000),
  width: 2,
  points: points,
  text: kind == InkKind.text ? 'p' : '',
);

void main() {
  const reach = 0.015;

  test('a stroke the eraser misses comes back untouched', () {
    final i = _line(const [Offset(0.1, 0.1), Offset(0.3, 0.1)]);
    final left = eraseFrom(i, const Offset(0.2, 0.5), reach, letterAspect);
    expect(left, hasLength(1));
    expect(identical(left.single, i), isTrue);
  });

  test('erasing the middle of a line splits it in two', () {
    // Two points only: the cut must still land in the middle.
    final i = _line(const [Offset(0.1, 0.1), Offset(0.5, 0.1)]);
    final left = eraseFrom(i, const Offset(0.3, 0.1), reach, letterAspect);
    expect(left, hasLength(2));
    final (a, b) = (left[0], left[1]);
    expect(a.points.first, const Offset(0.1, 0.1));
    expect(a.points.last.dx, lessThan(0.3 - reach));
    expect(b.points.first.dx, greaterThan(0.3 + reach));
    expect(b.points.last, const Offset(0.5, 0.1));
    // Each piece keeps the stroke's look.
    expect(a.width, i.width);
    expect(b.kind, InkKind.pen);
  });

  test('erasing an end shortens the stroke', () {
    final i = _line(const [Offset(0.1, 0.1), Offset(0.5, 0.1)]);
    final left = eraseFrom(i, const Offset(0.5, 0.1), reach, letterAspect);
    expect(left, hasLength(1));
    expect(left.single.points.first, const Offset(0.1, 0.1));
    expect(left.single.points.last.dx, lessThan(0.5 - reach));
  });

  test('pressures follow the points they belong to', () {
    const i = InkItem(
      kind: InkKind.pen,
      layer: 0,
      color: Color(0xFF000000),
      width: 2,
      points: [Offset(0.1, 0.1), Offset(0.5, 0.1)],
      pressures: [0, 1],
    );
    final left = eraseFrom(i, const Offset(0.3, 0.1), reach, letterAspect);
    for (final piece in left) {
      expect(piece.pressures, hasLength(piece.points.length));
    }
    expect(left.last.pressures.last, 1);
  });

  test('text and symbols go whole', () {
    final t = _line(const [Offset(0.2, 0.2)], kind: InkKind.text);
    expect(eraseFrom(t, const Offset(0.2, 0.2), reach, letterAspect), isEmpty);
  });

  test('erasing along a path fills the gaps of a quick swipe', () {
    // Two far-apart samples either side of the line still cut it.
    final i = _line(const [Offset(0.1, 0.3), Offset(0.5, 0.3)]);
    final kept = eraseAlong(
      [i],
      const [Offset(0.3, 0.1), Offset(0.3, 0.5)],
      reach,
      letterAspect,
    );
    expect(kept, hasLength(2));
  });

  test('erasing along a path that misses changes nothing', () {
    final i = _line(const [Offset(0.1, 0.3), Offset(0.5, 0.3)]);
    final path = [const Offset(0.7, 0.1), const Offset(0.7, 0.5)];
    expect(eraseAlong([i], path, reach, letterAspect), isNull);
    expect(
      eraseAlong(
        [i],
        [const Offset(0.3, 0.3)],
        reach,
        letterAspect,
        skip: (_) => true,
      ),
      isNull,
      reason: 'skipped items stay',
    );
  });
}
