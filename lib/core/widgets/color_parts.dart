import 'package:material_ui/material_ui.dart';

import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';

/// [c] as six hex digits, no `#` (alpha left out).
String hexOf(Color c) =>
    (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

/// The opaque color six hex digits (with or without `#`) spell, or null.
Color? colorFromHex(String text) {
  final t = text.trim().replaceFirst('#', '');
  if (t.length != 6) return null;
  final v = int.tryParse(t, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

/// The same color, opaque, compared by value.
bool sameColor(Color? a, Color? b) =>
    a != null &&
    b != null &&
    (a.toARGB32() | 0xFF000000) == (b.toARGB32() | 0xFF000000);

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

/// The hue bar's rainbow, red round to red.
const hueGradient = LinearGradient(
  colors: [
    Color(0xFFFF0000),
    Color(0xFFFFFF00),
    Color(0xFF00FF00),
    Color(0xFF00FFFF),
    Color(0xFF0000FF),
    Color(0xFFFF00FF),
    Color(0xFFFF0000),
  ],
);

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
    this.labelWidth = 84,
    super.key,
  });

  final String label;
  final double value;

  /// The value as read out, for a position 0 to 1.
  final String Function(double) show;
  final Gradient track;
  final bool checker;
  final ValueChanged<double> onChanged;

  /// Room for the label; 0 leaves it out (it is still read out).
  final double labelWidth;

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
          if (labelWidth > 0)
            SizedBox(
              width: labelWidth,
              child: ExcludeSemantics(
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
                          child: const ColorThumb(size: 18),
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

/// The round handle on a color bar or square.
class ColorThumb extends StatelessWidget {
  const ColorThumb({required this.size, super.key});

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

/// Saturation (across) and brightness (up) of [color]'s hue.
class ToneSquare extends StatelessWidget {
  const ToneSquare({
    required this.color,
    required this.label,
    required this.onChanged,
    super.key,
  });

  final HSVColor color;
  final String label;
  final void Function(double saturation, double value) onChanged;

  @override
  Widget build(BuildContext context) {
    final c = color;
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
            // Only the colors are clipped round: the handle stays whole
            // at the edges.
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white,
                                HSVColor.fromAHSV(1, c.hue, 1, 1).toColor(),
                              ],
                            ),
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Color(0xFF000000), Color(0x00000000)],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: c.saturation * size.width - 8,
                  top: (1 - c.value) * size.height - 8,
                  child: const ColorThumb(size: 16),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
