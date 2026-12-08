import 'package:material_ui/material_ui.dart';

import 'tool_settings.dart';

/// The rail's Eraser icon: a small eraser in the top left with a badge in
/// the bottom right for how it erases: a wave for drag across, a dashed
/// square for draw a box, a tapped dot for tap.
class EraserGlyph extends StatelessWidget {
  const EraserGlyph({
    required this.mode,
    required this.color,
    this.size = 19.2,
    super.key,
  });

  final EraseMode mode;
  final Color color;

  /// Matches a 16px [AppIcon], which draws its glyph 1.2 times larger.
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: EraserGlyphPainter(mode, color),
  );
}

class EraserGlyphPainter extends CustomPainter {
  const EraserGlyphPainter(this.mode, this.color);

  final EraseMode mode;
  final Color color;

  /// The eraser, in a 24-unit square: a block tipped 45°, its rubbing end
  /// split off.
  static final Path _eraser = Path()
    ..moveTo(9.5, 19.5)
    ..lineTo(4, 14)
    ..arcToPoint(const Offset(4, 11.9), radius: const Radius.circular(1.5))
    ..lineTo(12.4, 3.5)
    ..arcToPoint(const Offset(14.5, 3.5), radius: const Radius.circular(1.5))
    ..lineTo(20, 9)
    ..arcToPoint(const Offset(20, 11.1), radius: const Radius.circular(1.5))
    ..lineTo(11.6, 19.5)
    ..close()
    ..moveTo(7.5, 9)
    ..lineTo(15, 16.5);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..scale(0.68)
      // Same weight as the badge once scaled down.
      ..drawPath(_eraser, Paint.from(line)..strokeWidth = 2 / 0.68)
      ..restore();
    switch (mode) {
      case EraseMode.drag:
        canvas.drawPath(
          Path()
            ..moveTo(13, 20.5)
            ..cubicTo(14.4, 18.3, 15.6, 22.7, 17, 20.5)
            ..cubicTo(18.4, 18.3, 19.6, 22.7, 21, 20.5),
          line,
        );
      case EraseMode.box:
        final box = Path()
          ..addRRect(
            RRect.fromLTRBR(14, 14, 22, 22, const Radius.circular(1.2)),
          );
        for (final m in box.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 4.2) {
            canvas.drawPath(m.extractPath(d, d + 2), line);
          }
        }
      case EraseMode.tap:
        canvas
          ..drawCircle(const Offset(18, 18), 4, line)
          ..drawCircle(
            const Offset(18, 18),
            1.3,
            Paint()..color = color,
          );
    }
  }

  @override
  bool shouldRepaint(EraserGlyphPainter old) =>
      old.mode != mode || old.color != color;
}
