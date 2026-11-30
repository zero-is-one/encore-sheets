import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';

/// Circular progress for a goal: an amber arc for [fraction] (0–1) over a
/// faint track, emerald once the goal is met. [child] sits in the middle.
class GoalRing extends StatelessWidget {
  const GoalRing({
    required this.fraction,
    required this.size,
    this.stroke,
    this.child,
    super.key,
  });

  final double fraction;
  final double size;
  final double? stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _RingPainter(fraction, stroke ?? max(3, size / 11)),
      child: Center(child: child),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.stroke);

  final double fraction;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    canvas.drawArc(
      arc,
      0,
      2 * pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = EncoreColors.white(0.08),
    );
    if (fraction <= 0) return;
    canvas.drawArc(
      arc,
      -pi / 2,
      2 * pi * fraction.clamp(0, 1),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = fraction >= 1 ? EncoreColors.emerald : EncoreColors.amber,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.stroke != stroke;
}
