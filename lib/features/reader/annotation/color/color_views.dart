import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/color_parts.dart';

/// A round color swatch [size] across, ringed white when [on]; [child] sits
/// in it (a + or a mark).
class PickerDot extends StatelessWidget {
  const PickerDot({
    required this.color,
    required this.label,
    required this.onTap,
    this.on = false,
    this.size = 24,
    this.onLongPress,
    this.decoration,
    this.child,
    super.key,
  });

  final Color? color;
  final String label;
  final bool on;
  final double size;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Paints the dot instead of [color] (the rainbow of the custom swatch).
  final Decoration? decoration;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: SizedBox.square(
          dimension: size + 8,
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration:
                  decoration ??
                  BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(
                      color: on ? Colors.white : EncoreColors.white(0.3),
                      width: on ? 2 : 1,
                    ),
                  ),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The Grid view: a row of greys over rows of hues, light to dark.
class ColorGrid extends StatelessWidget {
  const ColorGrid({required this.selected, required this.onPick, super.key});

  final Color selected;
  final ValueChanged<Color> onPick;

  static const _hues = [0.0, 25, 45, 140, 175, 210, 255, 300];
  static const _lightness = [0.85, 0.7, 0.55, 0.45, 0.32, 0.2];

  static final colors = <Color>[
    for (final g in const [1.0, 0.88, 0.72, 0.56, 0.4, 0.26, 0.13, 0.0])
      HSLColor.fromAHSL(1, 0, 0, g).toColor(),
    for (final l in _lightness)
      for (final h in _hues)
        HSLColor.fromAHSL(1, h.toDouble(), 0.75, l).toColor(),
  ];

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 8,
    mainAxisSpacing: 3,
    crossAxisSpacing: 3,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    children: [
      for (final c in colors)
        Semantics(
          button: true,
          selected: sameColor(c, selected),
          label: '#${hexOf(c)}',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => onPick(c),
            child: Container(
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(6),
                border: sameColor(c, selected)
                    ? Border.all(color: Colors.white, width: 2.5)
                    : Border.all(color: EncoreColors.white(0.12)),
              ),
            ),
          ),
        ),
    ],
  );
}

/// The Spectrum view: saturation and brightness in a square over a hue
/// bar.
class ColorSpectrum extends StatelessWidget {
  const ColorSpectrum({required this.hsv, required this.onChanged, super.key});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 150,
          child: ToneSquare(
            color: hsv,
            label: l10n.annotationStudioTone,
            onChanged: (s, v) => onChanged(hsv.withSaturation(s).withValue(v)),
          ),
        ),
        const SizedBox(height: 8),
        GradientSlider(
          label: l10n.annotationStudioHue,
          labelWidth: 0,
          value: hsv.hue / 360,
          show: (v) => '${(v * 360).round()}°',
          track: hueGradient,
          onChanged: (v) => onChanged(hsv.withHue(v * 359.9)),
        ),
      ],
    );
  }
}

/// The Sliders view: red, green and blue, 0 to 255.
class ColorSliders extends StatelessWidget {
  const ColorSliders({required this.color, required this.onChanged, super.key});

  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = color;
    int byte(double v) => (v * 255).round().clamp(0, 255);
    Widget bar(
      String label,
      double v,
      Color from,
      Color to,
      Color Function(int) at,
    ) => GradientSlider(
      label: label,
      labelWidth: 52,
      value: v,
      show: (v) => '${byte(v)}',
      track: LinearGradient(colors: [from, to]),
      onChanged: (v) => onChanged(at(byte(v))),
    );
    final (r, g, b) = (byte(c.r), byte(c.g), byte(c.b));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        bar(
          l10n.colorPickerRed,
          c.r,
          Color.fromARGB(255, 0, g, b),
          Color.fromARGB(255, 255, g, b),
          (v) => Color.fromARGB(255, v, g, b),
        ),
        bar(
          l10n.colorPickerGreen,
          c.g,
          Color.fromARGB(255, r, 0, b),
          Color.fromARGB(255, r, 255, b),
          (v) => Color.fromARGB(255, r, v, b),
        ),
        bar(
          l10n.colorPickerBlue,
          c.b,
          Color.fromARGB(255, r, g, 0),
          Color.fromARGB(255, r, g, 255),
          (v) => Color.fromARGB(255, r, g, v),
        ),
      ],
    );
  }
}
