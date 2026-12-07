import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/color_parts.dart';
import 'stamp_draft.dart';

/// The stamp maker's color block (Draw): saturation and brightness in a
/// square, hue, transparency and line width as bars, and a swatch of the
/// pen as it draws.
class StudioColor extends StatelessWidget {
  const StudioColor({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = draft;
    final pen = d.pen;
    const w = drawLineWidths;
    return Container(
      height: 124,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 112,
            height: 104,
            child: ToneSquare(
              color: pen,
              label: l10n.annotationStudioTone,
              onChanged: (s, v) =>
                  d.set(() => d.pen = pen.withSaturation(s).withValue(v)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GradientSlider(
                  label: l10n.annotationStudioHue,
                  value: pen.hue / 360,
                  show: (v) => '${(v * 360).round()}°',
                  track: hueGradient,
                  onChanged: (v) => d.set(() => d.pen = pen.withHue(v * 360)),
                ),
                GradientSlider(
                  label: l10n.annotationStudioTransparency,
                  value: 1 - d.penAlpha,
                  show: (v) => '${(v * 100).round()}%',
                  checker: true,
                  track: LinearGradient(
                    colors: [
                      pen.toColor(),
                      pen.toColor().withValues(alpha: 0.1),
                    ],
                  ),
                  // Fully see-through would draw nothing.
                  onChanged: (v) =>
                      d.set(() => d.penAlpha = (1 - v).clamp(0.1, 1)),
                ),
                GradientSlider(
                  label: l10n.annotationStampSize,
                  value: (d.penWidth - w.min) / (w.max - w.min),
                  show: (v) => (w.min + v * (w.max - w.min)).toStringAsFixed(1),
                  track: LinearGradient(
                    colors: [EncoreColors.white(0.15), EncoreColors.white(0.3)],
                  ),
                  onChanged: (v) =>
                      d.set(() => d.penWidth = w.min + v * (w.max - w.min)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            label: l10n.annotationStudioPenColour,
            child: SizedBox(
              width: 28,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CustomPaint(
                  painter: const CheckerPainter(cell: 7),
                  child: ColoredBox(color: d.penColor),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
