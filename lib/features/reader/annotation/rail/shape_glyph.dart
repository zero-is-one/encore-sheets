import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../ink/ink_paint_parts.dart';
import '../shape_kind.dart';
import 'shape_look.dart';

/// A small drawing of [kind]: in one color for the rail, or in the style
/// it's drawn in for its tile in the Shapes options.
class ShapeGlyph extends StatelessWidget {
  const ShapeGlyph({
    required this.kind,
    required this.color,
    this.size = 22,
    super.key,
  }) : look = null;

  const ShapeGlyph.styled({
    required this.kind,
    required this.look,
    this.size = 24,
    super.key,
  }) : color = EncoreColors.paperWhite;

  final ShapeKind kind;
  final Color color;
  final ShapeLook? look;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(kind, color, look),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.kind, this.color, this.look);

  final ShapeKind kind;
  final Color color;
  final ShapeLook? look;

  /// [c] as seen on the dark panel: near-black ink shows white.
  static Color _seen(Color c) =>
      c.computeLuminance() < 0.03 ? EncoreColors.paperWhite : c;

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
      case ShapeKind.cross:
        line(const [Offset(6, 6), Offset(18, 18)]);
        line(const [Offset(18, 6), Offset(6, 18)]);
      case ShapeKind.brace:
        p
          ..moveTo(15, 4)
          ..cubicTo(12, 4, 12, 5, 12, 8)
          ..cubicTo(12, 11, 12, 12, 8, 12)
          ..cubicTo(12, 12, 12, 13, 12, 16)
          ..cubicTo(12, 19, 12, 20, 15, 20);
      case ShapeKind.tick:
        line(const [Offset(5, 13), Offset(9, 17), Offset(19, 7)]);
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
    final l = look;
    if (l?.fill case final f? when kind.closed) {
      canvas.drawPath(
        path,
        Paint()
          ..color = _seen(f).withValues(alpha: math.max(0.5, l!.fillOpacity)),
      );
    }
    if (l != null && l.color == null) return;
    final line = l == null ? color : _seen(l.color!);
    canvas.drawPath(
      l != null && l.dashed ? _dashed(path) : path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = l == null ? 1.7 : 1.3 + math.min(l.size, 8) * 0.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = line.withValues(
          alpha: line.a * math.max(0.5, l?.opacity ?? 1),
        ),
    );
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
  bool shouldRepaint(_GlyphPainter old) =>
      old.kind != kind || old.color != color || old.look != look;
}
