import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../ink/ink_paint_parts.dart';
import '../shape_kind.dart';
import 'shape_look.dart';

/// A small drawing of [kind] in the style it's drawn in, [look]. Its colors
/// are the ones on the page, with a light edge around them so dark ink
/// shows on the dark panels.
class ShapeGlyph extends StatelessWidget {
  const ShapeGlyph({
    required this.kind,
    required this.look,
    this.size = 24,
    super.key,
  });

  final ShapeKind kind;
  final ShapeLook look;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(kind, look));
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.kind, this.look);

  final ShapeKind kind;
  final ShapeLook look;

  /// How far the light edge reaches past the shape.
  static const _edge = 1.25;

  /// [kind] drawn in a 24-unit square.
  Path _path() {
    final p = Path();
    void line(List<Offset> pts) {
      p.moveTo(pts.first.dx, pts.first.dy);
      for (final o in pts.skip(1)) {
        p.lineTo(o.dx, o.dy);
      }
    }

    switch (kind) {
      case ShapeKind.line:
        line(const [Offset(4, 20), Offset(20, 4)]);
      case ShapeKind.arrow:
        line(const [Offset(4, 20), Offset(20, 4)]);
        line(const [Offset(12, 4), Offset(20, 4), Offset(20, 12)]);
      case ShapeKind.twoWay:
        line(const [Offset(5, 19), Offset(19, 5)]);
        line(const [Offset(5, 13), Offset(5, 19), Offset(11, 19)]);
        line(const [Offset(13, 5), Offset(19, 5), Offset(19, 11)]);
      case ShapeKind.curvedArrow:
        p
          ..moveTo(4, 18)
          ..cubicTo(6, 9, 13, 6, 20, 11);
        line(const [Offset(14, 11.5), Offset(20, 11), Offset(19.2, 5)]);
      case ShapeKind.rectangle:
        p.addRect(const Rect.fromLTRB(4, 6, 20, 18));
      case ShapeKind.rounded:
        p.addRRect(RRect.fromLTRBR(4, 6, 20, 18, const Radius.circular(4)));
      case ShapeKind.ellipse:
        p.addOval(const Rect.fromLTRB(4, 5, 20, 19));
      case ShapeKind.star:
        p.addPolygon([
          for (var i = 0; i < 10; i++)
            const Offset(12, 12.5) +
                Offset(math.sin(i * math.pi / 5), -math.cos(i * math.pi / 5)) *
                    (i.isEven ? 9 : 4),
        ], true);
      case ShapeKind.cut:
        p.addRect(const Rect.fromLTRB(4, 5, 20, 19));
        line(const [Offset(4, 5), Offset(20, 19)]);
        line(const [Offset(20, 5), Offset(4, 19)]);
      case ShapeKind.brace:
        p
          ..moveTo(15, 4)
          ..cubicTo(12, 4, 12, 5, 12, 8)
          ..cubicTo(12, 11, 12, 12, 8, 12)
          ..cubicTo(12, 12, 12, 13, 12, 16)
          ..cubicTo(12, 19, 12, 20, 15, 20);
      case ShapeKind.pedal:
        line(const [
          Offset(4, 8),
          Offset(4, 16),
          Offset(20, 16),
          Offset(20, 8),
        ]);
      case ShapeKind.crescendo:
        line(const [Offset(20, 7), Offset(4, 12), Offset(20, 17)]);
      case ShapeKind.diminuendo:
        line(const [Offset(4, 7), Offset(20, 12), Offset(4, 17)]);
      case ShapeKind.slur:
        p
          ..moveTo(3, 15)
          ..cubicTo(8, 7, 16, 7, 21, 15);
      case ShapeKind.bracket:
        line(const [
          Offset(10, 4),
          Offset(6, 4),
          Offset(6, 20),
          Offset(10, 20),
        ]);
      case ShapeKind.volta:
        line(const [Offset(4, 18), Offset(4, 6), Offset(20, 6)]);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24;
    canvas.scale(scale);
    final path = _path();
    final outline = look.color;
    final fill = kind.closed ? look.fill : null;
    final line = outline != null && look.dashed ? _dashed(path) : path;
    final width = outline == null ? 0.0 : 1.3 + math.min(look.size, 8) * 0.2;
    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    // Faint styles are drawn no fainter than half, to stay readable.
    Color seen(Color c, double opacity) =>
        c.withValues(alpha: c.a * math.max(0.5, opacity));

    canvas.drawPath(line, stroke(EncoreColors.paperWhite, width + _edge * 2));
    if (fill != null) {
      canvas
        ..drawPath(path, Paint()..color = EncoreColors.paperWhite)
        ..drawPath(path, Paint()..color = seen(fill, look.fillOpacity));
    }
    if (outline != null) {
      canvas.drawPath(line, stroke(seen(outline, look.opacity), width));
    }
  }

  /// [path] in dashes; an arrow's heads (its later lines) stay solid.
  Path _dashed(Path path) {
    final arrow = switch (kind) {
      ShapeKind.arrow || ShapeKind.twoWay || ShapeKind.curvedArrow => true,
      _ => false,
    };
    final out = Path();
    for (final (n, m) in path.computeMetrics().indexed) {
      final part = m.extractPath(0, m.length);
      out.addPath(arrow && n > 0 ? part : dashed(part, 1), Offset.zero);
    }
    return out;
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.kind != kind || old.look != look;
}
