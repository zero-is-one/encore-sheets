import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// A loose, hand-drawn arrow from [from] to [to]: a curve with a gentle
/// wobble and two uneven strokes for the head. [progress] (0–1) draws it
/// on from the tail; the head appears at the end.
///
/// [bend] shapes the curve: [ArrowBend.side] leaves the tail sideways and
/// rises into the tip, [ArrowBend.up] leaves upward in an S.
class SketchArrowPainter extends CustomPainter {
  const SketchArrowPainter({
    required this.from,
    required this.to,
    required this.color,
    this.bend = ArrowBend.side,
    this.progress = 1,
  });

  final Offset from;
  final Offset to;
  final Color color;
  final ArrowBend bend;
  final double progress;

  /// The curve, tail to tip, before the wobble.
  Path get _curve {
    final rise = from.dy - to.dy;
    final (c1, c2) = switch (bend) {
      ArrowBend.side => (
        Offset(from.dx + (to.dx - from.dx) * 0.6, from.dy + 6),
        Offset(to.dx, to.dy + rise * 0.6),
      ),
      ArrowBend.up => (
        Offset(from.dx, from.dy - rise * 0.55),
        Offset(to.dx, to.dy + rise * 0.5),
      ),
    };
    return Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final metric = _curve.computeMetrics().first;
    final drawn = metric.length * progress.clamp(0, 1);

    // The shaft: points along the curve, nudged sideways by a slow wave
    // that fades out at both ends, so it looks drawn by hand.
    const step = 4.0;
    final shaft = Path();
    for (var d = 0.0; d <= drawn; d += step) {
      final p = _wobbled(metric, d);
      d == 0 ? shaft.moveTo(p.dx, p.dy) : shaft.lineTo(p.dx, p.dy);
    }
    final end = _wobbled(metric, drawn);
    shaft.lineTo(end.dx, end.dy);
    canvas.drawPath(shaft, paint);

    if (progress < 0.97) return;
    // The head: two short strokes back from the tip, a little uneven.
    final tangent = metric.getTangentForOffset(metric.length)!;
    final back = math.atan2(-tangent.vector.dy, -tangent.vector.dx);
    final tip = _wobbled(metric, metric.length);
    for (final (turn, length) in [(0.5, 17.0), (-0.44, 14.0)]) {
      final a = back + turn;
      final out = tip + Offset(math.cos(a), math.sin(a)) * length;
      final bow =
          Offset.lerp(tip, out, 0.5)! +
          Offset(math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)) *
              (turn > 0 ? 1.5 : -1.5);
      canvas.drawPath(
        Path()
          ..moveTo(out.dx, out.dy)
          ..quadraticBezierTo(bow.dx, bow.dy, tip.dx, tip.dy),
        paint,
      );
    }
  }

  /// The point [d] along [metric], pushed off the curve by the wobble.
  static Offset _wobbled(ui.PathMetric metric, double d) {
    final t = metric.getTangentForOffset(d)!;
    final along = d / metric.length;
    final fade = math.sin(math.pi * along);
    final off =
        (math.sin(along * math.pi * 3.2 + 0.6) * 2.2 +
            math.sin(along * math.pi * 9) * 0.6) *
        fade;
    final normal = Offset(-t.vector.dy, t.vector.dx);
    return t.position + normal * off;
  }

  @override
  bool shouldRepaint(SketchArrowPainter old) =>
      old.from != from ||
      old.to != to ||
      old.color != color ||
      old.bend != bend ||
      old.progress != progress;
}

/// How a [SketchArrowPainter] curve leaves its tail.
enum ArrowBend { side, up }
