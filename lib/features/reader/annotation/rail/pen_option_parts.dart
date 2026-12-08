import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import 'option_parts.dart';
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

/// The Pencil's Stroke section: folded, one row naming the smoothing and
/// what's on; unfolded, the smoothing choices and the Pressure and Dashed
/// switches.
class StrokeSection extends StatelessWidget {
  const StrokeSection({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final t = ToolSettings.shared;
    final open = s.strokeOpen;
    final summary = [
      t.smoothing.label(l10n),
      if (t.pressure) l10n.annotationPressure,
      if (t.dashed) l10n.annotationDashed,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: open,
          child: SizedBox(
            height: 44,
            child: Tap(
              radius: 10,
              color: EncoreColors.white(0.05),
              onTap: () => s.update(() => s.strokeOpen = !open),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Text(
                      l10n.annotationStroke,
                      style: EncoreText.sans(size: 13, weight: FontWeight.w500),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: open
                          ? const SizedBox.shrink()
                          : Text(
                              summary,
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EncoreText.sans(
                                size: 12,
                                color: EncoreColors.white(0.6),
                              ),
                            ),
                    ),
                    const SizedBox(width: 6),
                    AppIcon(
                      open ? TablerIcons.chevron_up : TablerIcons.chevron_down,
                      size: 16,
                      color: EncoreColors.white(0.8),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (open) ...[
          OptionLabel(l10n.annotationSmoothing),
          OptionChoices(
            labels: [for (final m in Smoothing.values) m.label(l10n)],
            selected: t.smoothing.index,
            onSelect: (i) => t.set(() => t.smoothing = Smoothing.values[i]),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OptionChip(
                label: l10n.annotationPressure,
                on: t.pressure,
                onTap: () => t.set(() => t.pressure = !t.pressure),
              ),
              OptionChip(
                label: l10n.annotationDashed,
                on: t.dashed,
                onTap: () => t.set(() => t.dashed = !t.dashed),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
