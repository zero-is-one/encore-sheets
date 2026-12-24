import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/pdf/page_shape.dart';
import '../../../../core/theme/encore_colors.dart';
import '../annotation_session.dart';
import 'ink_lasso.dart';
import 'ink_model.dart';
import 'ink_text_metrics.dart';

/// The two wings of an arrowhead at [tip], pointing away from [from], on a
/// page of [aspect] (width over height). Measured in page widths both ways,
/// so the wings are as long as each other and lean out evenly on the page.
(Offset, Offset) _wings(Offset from, Offset tip, double aspect) {
  final d = (tip - from).scale(1, 1 / aspect);
  final len = d.distance;
  final u = d / len;
  final head = math.min(0.025, len / 3);
  Offset wing(double angle) {
    final c = math.cos(angle);
    final s = math.sin(angle);
    final back = Offset(u.dx * c - u.dy * s, u.dx * s + u.dy * c) * head;
    return tip - back.scale(1, aspect);
  }

  return (wing(0.5), wing(-0.5));
}

/// A shape's curve from [a] to [b], bowed by a fifth of its length, and the
/// point it bends towards. Left to right it arches up, right to left down.
(List<Offset>, Offset) _arc(Offset a, Offset b) {
  final d = b - a;
  final control = (a + b) / 2 + Offset(d.dy, -d.dx) * 0.4;
  return (
    [for (var i = 0; i <= 32; i++) _bend(a, control, b, i / 32)],
    control,
  );
}

/// [t] of the way along the quadratic curve from [a] to [b].
Offset _bend(Offset a, Offset control, Offset b, double t) =>
    a * ((1 - t) * (1 - t)) + control * (2 * t * (1 - t)) + b * (t * t);

/// The outline of [shape] dragged from [a] to [b], as one stroke's points
/// (page fractions). Hairpins open towards [b] (crescendo) or close. A
/// slur dragged left to right arches up, right to left it hangs down.
/// Arrowheads are shaped for a page of [aspect] (width over height).
List<Offset> shapePoints(
  ShapeKind shape,
  Offset a,
  Offset b, {
  double aspect = letterAspect,
}) {
  final box = Rect.fromPoints(a, b);
  switch (shape) {
    case ShapeKind.line:
      return [a, b];
    case ShapeKind.arrow:
      if (a == b) return [a, b];
      final (w1, w2) = _wings(a, b, aspect);
      return [a, b, w1, b, w2];
    case ShapeKind.twoWay:
      if (a == b) return [a, b];
      final (a1, a2) = _wings(b, a, aspect);
      final (b1, b2) = _wings(a, b, aspect);
      return [a1, a, a2, a, b, b1, b, b2];
    case ShapeKind.curvedArrow:
      if (a == b) return [a, b];
      final (pts, control) = _arc(a, b);
      final (w1, w2) = _wings(control, b, aspect);
      return [...pts, w1, b, w2];
    case ShapeKind.rectangle:
      return [a, Offset(b.dx, a.dy), b, Offset(a.dx, b.dy), a];
    case ShapeKind.rounded:
      final r = math.min(0.015, math.min(box.width, box.height) / 2);
      Iterable<Offset> corner(Offset c, double from) sync* {
        for (var i = 0; i <= 6; i++) {
          final t = from + i / 6 * math.pi / 2;
          yield c + Offset(math.cos(t), math.sin(t)) * r;
        }
      }

      final pts = [
        ...corner(Offset(box.right - r, box.bottom - r), 0),
        ...corner(Offset(box.left + r, box.bottom - r), math.pi / 2),
        ...corner(Offset(box.left + r, box.top + r), math.pi),
        ...corner(Offset(box.right - r, box.top + r), math.pi * 1.5),
      ];
      return [...pts, pts.first];
    case ShapeKind.pedal:
      // Along the bottom of the drag; a flat drag still gets its hooks.
      final top = box.bottom - math.max(box.height, 0.012);
      return [
        Offset(box.left, top),
        box.bottomLeft,
        box.bottomRight,
        Offset(box.right, top),
      ];
    case ShapeKind.slur:
      return _arc(a, b).$1;
    case ShapeKind.star:
      return [
        for (var i = 0; i <= 10; i++)
          box.center +
              Offset(
                    box.width / 2 * math.sin(i % 10 * math.pi / 5),
                    box.height / -2 * math.cos(i % 10 * math.pi / 5),
                  ) *
                  (i.isEven ? 1 : 0.4),
      ];
    case ShapeKind.cut:
      // The box and both diagonals in one stroke: one diagonal goes out and
      // back, which is drawn once. Not near either end of the stroke, where
      // it would pass for an arrowhead.
      return [
        box.topRight,
        box.bottomLeft,
        box.topLeft,
        box.bottomRight,
        box.topLeft,
        box.topRight,
        box.bottomRight,
        box.bottomLeft,
      ];
    case ShapeKind.brace:
      // Points back to where the drag started, as a bracket's back does.
      final arm = math.max(box.width, 0.012) * (a.dx <= b.dx ? 1 : -1);
      final tip = a.dx + arm;
      final spine = a.dx + arm / 2;
      final q = math.min(0.015, box.height / 4);
      final mid = box.center.dy;
      Iterable<Offset> turn(Offset from, Offset corner, Offset to) => [
        for (var i = 0; i <= 8; i++) _bend(from, corner, to, i / 8),
      ];
      return [
        ...turn(
          Offset(tip, box.top),
          Offset(spine, box.top),
          Offset(spine, box.top + q),
        ),
        ...turn(Offset(spine, mid - q), Offset(spine, mid), Offset(a.dx, mid)),
        ...turn(
          Offset(a.dx, mid),
          Offset(spine, mid),
          Offset(spine, mid + q),
        ).skip(1),
        ...turn(
          Offset(spine, box.bottom - q),
          Offset(spine, box.bottom),
          Offset(tip, box.bottom),
        ),
      ];
    case ShapeKind.bracket:
      // Opens away from where the drag started.
      final arm = math.max(box.width, 0.006);
      final back = a.dx;
      final tip = a.dx <= b.dx ? back + arm : back - arm;
      return [
        Offset(tip, box.top),
        Offset(back, box.top),
        Offset(back, box.bottom),
        Offset(tip, box.bottom),
      ];
    case ShapeKind.volta:
      return [box.bottomLeft, box.topLeft, box.topRight];
    case ShapeKind.ellipse:
      final c = (a + b) / 2;
      final rx = (b.dx - a.dx).abs() / 2;
      final ry = (b.dy - a.dy).abs() / 2;
      return [
        for (var i = 0; i <= 48; i++)
          c +
              Offset(
                rx * math.cos(i / 48 * 2 * math.pi),
                ry * math.sin(i / 48 * 2 * math.pi),
              ),
      ];
    case ShapeKind.crescendo || ShapeKind.diminuendo:
      // Drawn left to right, opening by a fixed spread.
      final left = Offset(math.min(a.dx, b.dx), (a.dy + b.dy) / 2);
      final right = Offset(math.max(a.dx, b.dx), (a.dy + b.dy) / 2);
      const spread = Offset(0, 0.012);
      return shape == ShapeKind.crescendo
          ? [right - spread, left, right + spread]
          : [left - spread, right, left + spread];
  }
}

/// The dashed-looking box drawn while dragging out a selection.
class SelectionBoxPainter extends CustomPainter {
  const SelectionBoxPainter(this.box);

  /// In page fractions.
  final Rect box;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(
      box.left * size.width,
      box.top * size.height,
      box.right * size.width,
      box.bottom * size.height,
    );
    canvas
      ..drawRect(r, Paint()..color = const Color(0x1FF5B841))
      ..drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = EncoreColors.amber,
      );
  }

  @override
  bool shouldRepaint(SelectionBoxPainter old) => old.box != box;
}

/// Whether [i] passes within [reach] of [at] (page fractions) on a page of
/// [aspect] (width over height).
bool inkTouches(InkItem i, Offset at, double reach, double aspect) {
  // Text with no fill: only its lines, so the music between them can still
  // be tapped. Filled, the whole box.
  if (i.kind == InkKind.text && i.style.fill == null && i.points.isNotEmpty) {
    final o = i.points.first;
    for (final r in inkTextExtent(i.text, i.width, i.style).lines) {
      final line = Rect.fromLTWH(
        o.dx + r.left / 800,
        o.dy + r.top / 800 * aspect,
        r.width / 800,
        r.height / 800 * aspect,
      );
      if (line.inflate(reach).contains(at)) return true;
    }
    return false;
  }
  if (!i.isStroke || i.style.box) {
    return i.boundsOn(aspect).inflate(reach).contains(at);
  }
  final pts = i.points;
  if (i.isFilledShape && insideLoop(at, pts)) return true;
  for (var n = 0; n < pts.length; n++) {
    final a = pts[n];
    final b = n + 1 < pts.length ? pts[n + 1] : a;
    if (_distance(at, a, b) < reach + i.width / 1600) return true;
  }
  return false;
}

/// Distance from [p] to the segment [a]–[b].
double _distance(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len = ab.distanceSquared;
  if (len == 0) return (p - a).distance;
  final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

/// The see-through red trail an eraser drag leaves until the finger lifts:
/// what will be rubbed out. [path] is in page fractions and [reach] the
/// eraser's radius in them too.
class EraseTrailPainter extends CustomPainter {
  const EraseTrailPainter(this.path, this.reach, this.count, {super.repaint});

  final List<Offset> path;
  final double reach;

  /// How many points [path] had when painted ([path] grows in place).
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    if (path.isEmpty) return;
    // In page fractions, as the eraser measures, so its round end comes out
    // as wide and tall as what it reaches.
    canvas
      ..save()
      ..scale(size.width, size.height);
    final paint = Paint()
      ..color = const Color(0x55E53935)
      ..style = PaintingStyle.stroke
      ..strokeWidth = reach * 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final line = Path()..moveTo(path.first.dx, path.first.dy);
    for (final p in path.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    // A lone point still shows as a dot.
    if (path.length == 1) line.lineTo(path.first.dx, path.first.dy);
    canvas
      ..drawPath(line, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(EraseTrailPainter old) =>
      old.count != count || old.reach != reach || !identical(old.path, path);
}
