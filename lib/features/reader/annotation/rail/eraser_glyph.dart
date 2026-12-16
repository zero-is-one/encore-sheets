import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tool_settings.dart';

/// The Eraser's icon, on the rail and in its options: a tipped eraser doing
/// what it's set to. For drag across it leaves a line behind it, for draw a
/// box it sits in a frame's corners, and for tap it strikes with three
/// short rays.
class EraserGlyph extends StatelessWidget {
  const EraserGlyph({
    required this.mode,
    required this.color,
    this.size = 22,
    super.key,
  });

  final EraseMode mode;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: EraserGlyphPainter(mode, color),
  );
}

/// Paints an [EraserGlyph] on a 24-unit square.
class EraserGlyphPainter extends CustomPainter {
  const EraserGlyphPainter(this.mode, this.color);

  final EraseMode mode;
  final Color color;

  static const _weight = 1.8;

  /// The eraser lying flat round the origin, and its rubbing end.
  static final _body = RRect.fromLTRBR(
    -8,
    -4.6,
    8,
    4.6,
    const Radius.circular(1.8),
  );
  static final _end = RRect.fromLTRBAndCorners(
    -8,
    -4.6,
    -2,
    4.6,
    topLeft: const Radius.circular(1.8),
    bottomLeft: const Radius.circular(1.8),
  );

  /// A frame's four corners.
  static final _corners = Path()
    ..moveTo(2, 6.5)
    ..lineTo(2, 4)
    ..arcToPoint(const Offset(4, 2), radius: const Radius.circular(2))
    ..lineTo(6.5, 2)
    ..moveTo(17.5, 2)
    ..lineTo(20, 2)
    ..arcToPoint(const Offset(22, 4), radius: const Radius.circular(2))
    ..lineTo(22, 6.5)
    ..moveTo(22, 17.5)
    ..lineTo(22, 20)
    ..arcToPoint(const Offset(20, 22), radius: const Radius.circular(2))
    ..lineTo(17.5, 22)
    ..moveTo(6.5, 22)
    ..lineTo(4, 22)
    ..arcToPoint(const Offset(2, 20), radius: const Radius.circular(2))
    ..lineTo(2, 17.5);

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _weight
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..scale(size.width / 24);
    switch (mode) {
      case EraseMode.drag:
        _eraser(canvas, line, const Offset(13, 9.5), 0.94);
        canvas.drawLine(const Offset(12, 21.5), const Offset(21.5, 21.5), line);
      case EraseMode.box:
        canvas.drawPath(_corners, line);
        _eraser(canvas, line, const Offset(12, 12), 0.62);
      case EraseMode.tap:
        _eraser(canvas, line, const Offset(14.2, 9.8), 0.86);
        canvas
          ..drawLine(const Offset(2.2, 13.8), const Offset(3.8, 14.4), line)
          ..drawLine(const Offset(4, 20.5), const Offset(5.5, 19), line)
          ..drawLine(const Offset(10, 22), const Offset(9.5, 20.2), line);
    }
    canvas.restore();
  }

  /// The eraser [scale]d round [at] with its solid rubbing end down to the
  /// left, its outline as heavy as [line].
  void _eraser(Canvas canvas, Paint line, Offset at, double scale) {
    final outline = Paint.from(line)..strokeWidth = _weight / scale;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-math.pi / 4)
      ..scale(scale)
      ..drawRRect(_body, outline)
      ..drawRRect(_end, outline)
      ..drawRRect(_end, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(EraserGlyphPainter old) =>
      old.mode != mode || old.color != color;
}
