import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// A wave in the pen's [color], [width] (kept to what fits) and
/// [opacity], dashed when [dashed], its ends cut square when [flat].
class PenSamplePainter extends CustomPainter {
  const PenSamplePainter({
    required this.color,
    required this.width,
    required this.opacity,
    this.dashed = false,
    this.flat = false,
  });

  final Color color;
  final double width;
  final double opacity;
  final bool dashed;
  final bool flat;

  @override
  void paint(Canvas canvas, Size size) {
    final w = math.min(width, size.height * 0.4);
    final path = Path()
      ..moveTo(w / 2 + 2, size.height * 0.7)
      ..cubicTo(
        size.width * 0.35,
        0,
        size.width * 0.6,
        size.height,
        size.width - w / 2 - 2,
        size.height * 0.3,
      );
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeCap = flat ? StrokeCap.butt : StrokeCap.round;
    if (!dashed) {
      canvas.drawPath(path, paint);
      return;
    }
    final dash = math.max(6.0, w * 2.5);
    for (final PathMetric m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += dash * 1.8) {
        canvas.drawPath(m.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(PenSamplePainter old) =>
      old.color != color ||
      old.width != width ||
      old.opacity != opacity ||
      old.dashed != dashed ||
      old.flat != flat;
}

/// The width of a pen setting's label, the same as a slider's, so every
/// line of the pen editor lines up.
const penLabelWidth = 86.0;

TextStyle _labelStyle() =>
    EncoreText.sans(size: TextSize.footnote, color: EncoreColors.textTertiary);

/// One setting of a saved pen on a single line: its [label], then
/// [child] (segments, usually).
class PenLine extends StatelessWidget {
  const PenLine({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Row(
      children: [
        SizedBox(
          width: penLabelWidth,
          child: Text(label, style: _labelStyle()),
        ),
        Expanded(child: child),
      ],
    ),
  );
}

/// A switch on a single line: [label], then the switch at the end. The
/// whole line toggles.
class PenSwitchLine extends StatelessWidget {
  const PenSwitchLine({
    required this.label,
    required this.value,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: value,
    label: label,
    excludeSemantics: true,
    child: Tap(
      onTap: onTap,
      radius: 8,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Expanded(child: Text(label, style: _labelStyle())),
            // The line takes the tap; the switch only shows the state.
            EncoreSwitch(value: value, onTap: onTap, standalone: false),
          ],
        ),
      ),
    ),
  );
}
