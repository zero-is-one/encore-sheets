import 'package:encore_sheets/core/pdf/page_shape.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_erase.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_paint_parts.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_shapes.dart';
import 'package:encore_sheets/features/reader/annotation/rail/shape_look.dart';
import 'package:encore_sheets/features/reader/annotation/shape_kind.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _a = Offset(0.2, 0.2);
const _b = Offset(0.6, 0.4);
const _red = Color(0xFFDC2626);
const _yellow = Color(0xFFFACC15);

/// [kind]'s points on a page of [size].
List<Offset> _pixels(ShapeKind kind, Size size, [Offset to = _b]) => [
  for (final p in shapePoints(kind, _a, to, aspect: size.width / size.height))
    Offset(p.dx * size.width, p.dy * size.height),
];

void main() {
  test('arrowheads are found at any length and on any page', () {
    for (final size in const [Size(800, 1035), Size(1035, 800)]) {
      for (final to in const [
        Offset(0.22, 0.2),
        Offset(0.2, 0.22),
        Offset(0.9, 0.9),
      ]) {
        final why = '$size $to';
        expect(arrowShaft(_pixels(ShapeKind.arrow, size, to)), (
          0,
          1,
        ), reason: why);
        expect(arrowShaft(_pixels(ShapeKind.twoWay, size, to)), (
          3,
          4,
        ), reason: why);
        expect(arrowShaft(_pixels(ShapeKind.curvedArrow, size, to)), (
          0,
          32,
        ), reason: why);
      }
      for (final k in ShapeKind.values) {
        if (const [
          ShapeKind.arrow,
          ShapeKind.twoWay,
          ShapeKind.curvedArrow,
        ].contains(k)) {
          continue;
        }
        final pts = _pixels(k, size);
        expect(arrowShaft(pts), (0, pts.length - 1), reason: '$k');
      }
    }
  });

  test('an arrow is a line and two even wings, each from the tip', () {
    for (final size in const [Size(800, 1035), Size(1035, 800)]) {
      final heads = {
        ShapeKind.arrow: 1,
        ShapeKind.curvedArrow: 1,
        ShapeKind.twoWay: 2,
      };
      for (final MapEntry(key: kind, value: count) in heads.entries) {
        final pts = _pixels(kind, size);
        final (from, to) = arrowShaft(pts);
        final lines = strokePath(
          pts,
          const InkStyle(straight: true),
        ).computeMetrics().toList();
        expect(lines, hasLength(1 + count * 2), reason: '$kind');
        final wings = lines.skip(1).toList();
        for (final (n, m) in wings.indexed) {
          final tip = count == 2 && n < 2 ? pts[from] : pts[to];
          final start = m.getTangentForOffset(0)!.position;
          expect((start - tip).distance, closeTo(0, 0.01), reason: '$kind');
          expect(m.length, closeTo(wings.first.length, 0.01));
        }
      }
      // Both wings lean out from the line by the same angle.
      final p = _pixels(ShapeKind.arrow, size);
      final line = (p[1] - p[0]).direction;
      expect(
        (p[1] - p[2]).direction - line,
        closeTo(line - (p[3] - p[4]).direction, 0.001),
      );
    }
  });

  test("a dashed arrow's head stays solid; a cut draws each line once", () {
    const style = InkStyle(straight: true, dashed: true);
    const size = Size(800, 1035);
    final arrow = _pixels(ShapeKind.arrow, size);
    final lines = dashedStroke(arrow, style, 2).computeMetrics().toList();
    final wing = (arrow[2] - arrow[1]).distance;
    for (final m in lines.sublist(lines.length - 2)) {
      expect(m.length, closeTo(wing, 0.01));
    }

    // Its box and diagonals, none of them taken for an arrowhead.
    for (final size in const [
      Size(800, 1035),
      Size(800, 100),
      Size(80, 1035),
    ]) {
      final cut = _pixels(ShapeKind.cut, size);
      expect(arrowShaft(cut), (0, cut.length - 1));
      final box = Rect.fromPoints(cut[2], cut[3]);
      final drawn = strokePath(
        cut,
        const InkStyle(straight: true),
      ).computeMetrics().fold(0.0, (sum, m) => sum + m.length);
      final diagonal = (box.topLeft - box.bottomRight).distance;
      expect(
        drawn,
        closeTo((box.width + box.height + diagonal) * 2, 0.01),
        reason: '$size',
      );
    }
  });

  test('a filled shape is touched inside, and the eraser takes it whole', () {
    const inside = Offset(0.4, 0.3);
    final outline = const ShapeLook(color: _red)
        .ink(ShapeKind.rectangle, _a, _b);
    final filled = const ShapeLook(
      color: _red,
      fill: _yellow,
    ).ink(ShapeKind.rectangle, _a, _b);
    expect(inkTouches(outline, inside, 0.01, letterAspect), isFalse);
    expect(inkTouches(filled, inside, 0.01, letterAspect), isTrue);
    expect(eraseFrom(filled, inside, 0.01, letterAspect), isEmpty);
    // An outline loses only what's rubbed.
    expect(eraseFrom(outline, _a, 0.01, letterAspect), isNotEmpty);
  });

  test('only closed shapes take a fill, and it fades with the ink', () {
    const look = ShapeLook(color: _red, fill: _yellow, fillOpacity: 0.4);
    expect(look.ink(ShapeKind.slur, _a, _b).style.fill, isNull);
    final star = look.ink(ShapeKind.star, _a, _b);
    expect(star.isFilledShape, isTrue);
    expect(star.withOpacity(0.5).style.fill!.a, closeTo(0.2, 0.01));
    expect(InkStyle.fromJson(star.style.toJson()).fill!.a, closeTo(0.4, 0.01));
  });
}
