import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import 'option_parts.dart';
import 'option_steps.dart';
import 'option_tiles.dart';
import 'tool_settings.dart';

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

/// A round pen's stroke settings, always open: the smoothing as a slider
/// stopping at each level, then Pressure and Dashed as on/off tiles that
/// draw their mark.
class StrokeSection extends StatelessWidget {
  const StrokeSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = ToolSettings.shared;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        OptionSteps(
          label: l10n.annotationSmoothing,
          steps: [for (final m in Smoothing.values) m.label(l10n)],
          selected: t.smoothing.index,
          onSelect: (i) => t.set(() => t.smoothing = Smoothing.values[i]),
        ),
        OptionLabel(l10n.annotationLine),
        OptionToggles(
          toggles: [
            (
              glyph: TileGlyph.pressure,
              label: l10n.annotationPressure,
              on: t.pressure,
              onTap: () => t.set(() => t.pressure = !t.pressure),
            ),
            (
              glyph: TileGlyph.dashed,
              label: l10n.annotationDashed,
              on: t.dashed,
              onTap: () => t.set(() => t.dashed = !t.dashed),
            ),
          ],
        ),
      ],
    );
  }
}
