import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import 'stamp_draft.dart';

/// A see-through checkerboard, behind what may be transparent.
class CheckerPainter extends CustomPainter {
  const CheckerPainter({this.cell = 8, this.light = const Color(0xFFFFFFFF)});

  final double cell;
  final Color light;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = light);
    final dark = Paint()..color = const Color(0xFFE4E4E8);
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = y.isEven ? 1 : 0; x * cell < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), dark);
      }
    }
  }

  @override
  bool shouldRepaint(CheckerPainter old) =>
      old.cell != cell || old.light != light;
}

/// The stamp maker's colour block (Draw): saturation and brightness in a
/// square, hue, transparency and line width as bars, and a swatch of the
/// pen as it draws.
class StudioColour extends StatelessWidget {
  const StudioColour({required this.draft, super.key});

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
            child: _ToneSquare(
              colour: pen,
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
                  track: const LinearGradient(
                    colors: [
                      Color(0xFFFF0000),
                      Color(0xFFFFFF00),
                      Color(0xFF00FF00),
                      Color(0xFF00FFFF),
                      Color(0xFF0000FF),
                      Color(0xFFFF00FF),
                      Color(0xFFFF0000),
                    ],
                  ),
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

/// A bar to drag along, 0 to 1: [track] painted in it (over a
/// checkerboard when [checker]), its label on the left.
class GradientSlider extends StatelessWidget {
  const GradientSlider({
    required this.label,
    required this.value,
    required this.show,
    required this.track,
    required this.onChanged,
    this.checker = false,
    super.key,
  });

  final String label;
  final double value;

  /// The value as read out, for a position 0 to 1.
  final String Function(double) show;
  final Gradient track;
  final bool checker;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return Semantics(
      slider: true,
      label: label,
      value: show(v),
      increasedValue: show((v + 0.05).clamp(0, 1)),
      decreasedValue: show((v - 0.05).clamp(0, 1)),
      onIncrease: () => onChanged((v + 0.05).clamp(0, 1)),
      onDecrease: () => onChanged((v - 0.05).clamp(0, 1)),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: 10.5,
                weight: FontWeight.w600,
                color: EncoreColors.white(0.6),
              ).copyWith(letterSpacing: 0.5),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth;
                void at(Offset p) => onChanged((p.dx / width).clamp(0, 1));
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (e) => at(e.localPosition),
                  onHorizontalDragStart: (e) => at(e.localPosition),
                  onHorizontalDragUpdate: (e) => at(e.localPosition),
                  child: SizedBox(
                    height: 28,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 12,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: CustomPaint(
                            painter: checker
                                ? const CheckerPainter(
                                    cell: 6,
                                    light: Color(0xFFB8B8BE),
                                  )
                                : null,
                            child: DecoratedBox(
                              decoration: BoxDecoration(gradient: track),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                        Positioned(
                          left: v * width - 9,
                          child: const _Thumb(size: 18),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      border: Border.all(color: EncoreColors.ink, width: 2),
      boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 4)],
    ),
  );
}

/// Saturation (across) and brightness (up) of [colour]'s hue.
class _ToneSquare extends StatelessWidget {
  const _ToneSquare({
    required this.colour,
    required this.label,
    required this.onChanged,
  });

  final HSVColor colour;
  final String label;
  final void Function(double saturation, double value) onChanged;

  @override
  Widget build(BuildContext context) {
    final c = colour;
    return Semantics(
      label: label,
      value: '${(c.saturation * 100).round()}%, ${(c.value * 100).round()}%',
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          void at(Offset p) => onChanged(
            (p.dx / size.width).clamp(0, 1),
            1 - (p.dy / size.height).clamp(0, 1),
          );
          return GestureDetector(
            onTapDown: (e) => at(e.localPosition),
            onPanStart: (e) => at(e.localPosition),
            onPanUpdate: (e) => at(e.localPosition),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white,
                            HSVColor.fromAHSV(1, c.hue, 1, 1).toColor(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xFF000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: c.saturation * size.width - 8,
                    top: (1 - c.value) * size.height - 8,
                    child: const _Thumb(size: 16),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
