import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A clean curved arrow from [from] to [to]: an even stroke ending in a
/// solid triangular head. [progress] (0–1) draws it on from the tail; the
/// head grows in over the last stretch.
///
/// [bend] shapes the curve: [ArrowBend.side] leaves the tail sideways and
/// rises into the tip, [ArrowBend.up] leaves upward in an S.
class GuideArrowPainter extends CustomPainter {
  const GuideArrowPainter({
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

  static const _stroke = 2.0;
  static const _headLength = 13.0;
  static const _headWidth = 11.0;

  Path get _curve {
    final rise = from.dy - to.dy;
    final (c1, c2) = switch (bend) {
      ArrowBend.side => (
        Offset(from.dx + (to.dx - from.dx) * 0.6, from.dy),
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
    final metric = _curve.computeMetrics().first;
    final t = progress.clamp(0.0, 1.0);

    // The shaft stops at the head's base, so its round end never pokes
    // past the point.
    final shaftEnd = math.max(0.0, metric.length - _headLength * 0.8);
    canvas.drawPath(
      metric.extractPath(0, shaftEnd * t),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round,
    );

    // The head grows in over the last 15% of the draw.
    final grow = ((t - 0.85) / 0.15).clamp(0.0, 1.0);
    if (grow == 0) return;
    final tangent = metric.getTangentForOffset(metric.length)!;
    final dir = tangent.vector / tangent.vector.distance;
    final normal = Offset(-dir.dy, dir.dx);
    final base = to - dir * _headLength * grow;
    final half = _headWidth / 2 * grow;
    canvas.drawPath(
      Path()
        ..moveTo(to.dx, to.dy)
        ..lineTo(base.dx + normal.dx * half, base.dy + normal.dy * half)
        ..lineTo(base.dx - normal.dx * half, base.dy - normal.dy * half)
        ..close(),
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(GuideArrowPainter old) =>
      old.from != from ||
      old.to != to ||
      old.color != color ||
      old.bend != bend ||
      old.progress != progress;
}

/// How a [GuideArrowPainter] curve leaves its tail.
enum ArrowBend { side, up }
