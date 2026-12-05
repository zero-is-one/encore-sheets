import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../annotation_session.dart';
import 'ink_model.dart';

/// The outline of [shape] dragged from [a] to [b], as one stroke's points
/// (page fractions). Hairpins open towards [b] (crescendo) or close.
List<Offset> shapePoints(ShapeKind shape, Offset a, Offset b) {
  switch (shape) {
    case ShapeKind.line:
      return [a, b];
    case ShapeKind.arrow:
      final d = b - a;
      final len = d.distance;
      if (len == 0) return [a, b];
      final u = d / len;
      final head = math.min(0.025, len / 3);
      Offset wing(double angle) {
        final c = math.cos(angle);
        final s = math.sin(angle);
        return b - Offset(u.dx * c - u.dy * s, u.dx * s + u.dy * c) * head;
      }

      return [a, b, wing(0.5), b, wing(-0.5)];
    case ShapeKind.rectangle:
      return [a, Offset(b.dx, a.dy), b, Offset(a.dx, b.dy), a];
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
          ..color = const Color(0xFFF5B841),
      );
  }

  @override
  bool shouldRepaint(SelectionBoxPainter old) => old.box != box;
}

/// Whether [i] passes within [reach] of [at] (page fractions) on a page of
/// [aspect] (width over height).
bool inkTouches(InkItem i, Offset at, double reach, double aspect) {
  if (!i.isStroke || i.style.box) {
    return i.boundsOn(aspect).inflate(reach).contains(at);
  }
  final pts = i.points;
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
