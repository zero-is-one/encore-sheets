import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../annotation_session.dart';

/// A small drawing of [kind], for its tile in the Shapes options.
class ShapeGlyph extends StatelessWidget {
  const ShapeGlyph({
    required this.kind,
    required this.color,
    this.size = 22,
    super.key,
  });

  final ShapeKind kind;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(kind, color),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.kind, this.color);

  final ShapeKind kind;
  final Color color;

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
      case ShapeKind.dashed:
        for (var i = 0; i < 3; i++) {
          final s = 4 + i * 6.0;
          line([Offset(s, 24 - s), Offset(s + 3.5, 24 - s - 3.5)]);
        }
      case ShapeKind.rectangle:
        p.addRect(const Rect.fromLTRB(4, 6, 20, 18));
      case ShapeKind.rounded:
        p.addRRect(
          RRect.fromLTRBR(4, 6, 20, 18, const Radius.circular(4)),
        );
      case ShapeKind.ellipse:
        p.addOval(const Rect.fromLTRB(4, 5, 20, 19));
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
        line(const [Offset(10, 4), Offset(6, 4), Offset(6, 20), Offset(10, 20)]);
      case ShapeKind.volta:
        line(const [Offset(4, 18), Offset(4, 6), Offset(20, 6)]);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24;
    canvas
      ..scale(scale)
      ..drawPath(
        _path(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.kind != kind || old.color != color;
}
