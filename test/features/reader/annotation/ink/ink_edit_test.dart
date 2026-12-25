import 'dart:ui';

import 'package:encore_sheets/core/pdf/page_shape.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_edit.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _stamp(Offset at, double size) => InkItem(
  kind: InkKind.stamp,
  layer: 0,
  color: const Color(0xFF111111),
  width: size,
  points: [at],
  text: 'smufl:dynamicMF',
);

void main() {
  test('scaling grows the chosen items around their middle', () {
    final items = [
      _stamp(const Offset(0.4, 0.5), 30),
      _stamp(const Offset(0.6, 0.5), 30),
      _stamp(const Offset(0.1, 0.1), 30),
    ];
    final out = scaleChosen(items, {0, 1}, 2, aspect: letterAspect);
    expect(out[0].width, 60);
    expect(out[0].points.single.dx, closeTo(0.3, 1e-9));
    expect(out[1].points.single.dx, closeTo(0.7, 1e-9));
    expect(identical(out[2], items[2]), isTrue);
  });

  test('scaling stops at the smallest and largest size', () {
    final items = [_stamp(const Offset(0.5, 0.5), 40)];
    expect(
      scaleChosen(items, {0}, 100, aspect: letterAspect).single.width,
      maxInkSize,
    );
    expect(
      scaleChosen(items, {0}, 0.01, aspect: letterAspect).single.width,
      minInkSize,
    );
    expect(clampScale(items, {0}, 1.5), 1.5);
  });

  test('ink already past a limit never grows when made smaller, nor the '
      'other way', () {
    final small = [_stamp(const Offset(0.5, 0.5), 5)];
    expect(clampScale(small, {0}, 0.8), 1);
    expect(clampScale(small, {0}, 1), 1);
    expect(clampScale(small, {0}, 1.2), 1.2);
    final large = [_stamp(const Offset(0.5, 0.5), 300)];
    expect(clampScale(large, {0}, 1.2), 1);
    expect(clampScale(large, {0}, 0.9), 0.9);
  });

  test('a stroke scales its points and line width', () {
    const line = InkItem(
      kind: InkKind.pen,
      layer: 0,
      color: Color(0xFF111111),
      width: 2,
      points: [Offset(0.2, 0.2), Offset(0.4, 0.2)],
    );
    final s = line.scaled(0.5, const Offset(0.3, 0.2));
    expect(s.points, const [Offset(0.25, 0.2), Offset(0.35, 0.2)]);
    expect(s.width, 1);
  });

  test('duplicating adds moved copies and gives their indexes', () {
    final items = [
      _stamp(const Offset(0.4, 0.5), 30),
      _stamp(const Offset(0.6, 0.5), 30),
    ];
    final (far, _) = duplicateChosen(
      items,
      {1},
      const Offset(5, 5),
      aspect: 0.75,
    );
    final middle = far.last.boundsOn(0.75).center;
    expect(middle.dx, lessThanOrEqualTo(1.0001));
    expect(middle.dy, lessThanOrEqualTo(1.0001));

    final (all, copies) = duplicateChosen(
      items,
      {1},
      const Offset(0.1, 0),
      aspect: 0.75,
    );
    expect(all, hasLength(3));
    expect(copies, {2});
    expect(all[2].points.single.dx, closeTo(0.7, 1e-9));
    expect(chosenBounds(all, {9}, letterAspect), isNull);
  });
}
