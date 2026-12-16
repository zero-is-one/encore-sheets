import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../drawing_presets.dart';
import '../shape_kind.dart';
import 'option_controls.dart';
import 'shape_look.dart';

/// One shape's style: its outline's color, opacity, size and dashes, then a
/// closed shape's fill. Either color can be none, but not both.
class ShapeStyleControls extends StatelessWidget {
  const ShapeStyleControls({
    required this.kind,
    required this.look,
    required this.onChanged,
    required this.onColorPicker,
    required this.onFillPicker,
    required this.colorPickerOpen,
    required this.fillPickerOpen,
    super.key,
  });

  final ShapeKind kind;
  final ShapeLook look;
  final ValueChanged<ShapeLook> onChanged;

  /// Opens or closes the color picker for the outline, or the fill.
  final VoidCallback onColorPicker;
  final VoidCallback onFillPicker;
  final bool colorPickerOpen;
  final bool fillPickerOpen;

  /// [v] to the half point, without a trailing ".0".
  static String _size(double v) {
    final r = (v * 2).round() / 2;
    return r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filled = kind.closed && look.fill != null;
    Widget opacity(String? name, double value, ValueChanged<double> change) =>
        OptionStepSlider(
          label: l10n.annotationOptionOpacity,
          name: name,
          value: value,
          min: ShapeLook.opacities.min,
          max: ShapeLook.opacities.max,
          step: 0.1,
          shown: '${(value * 100).round()}%',
          onChanged: change,
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OptionColorLine(
          label: l10n.annotationOptionColor,
          colors: penColors,
          selected: look.color,
          none: filled ? l10n.annotationShapeNoOutline : null,
          onPick: (c) => onChanged(look.copyWith(color: () => c)),
          custom: l10n.colorPickerOpen,
          customOpen: colorPickerOpen,
          onCustom: onColorPicker,
        ),
        _Faded(
          faded: look.color == null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              opacity(
                null,
                look.opacity,
                (v) => onChanged(look.copyWith(opacity: v)),
              ),
              OptionStepSlider(
                label: l10n.annotationOptionSize,
                value: look.size,
                min: ShapeLook.sizes.min,
                max: ShapeLook.sizes.max,
                step: 0.5,
                shown: _size(look.size),
                onChanged: (v) => onChanged(look.copyWith(size: v)),
              ),
              const SizedBox(height: 4),
              OptionRow(
                label: l10n.annotationShapeLineStyle,
                child: Row(
                  spacing: 5,
                  children: [
                    for (final dashed in [false, true])
                      Expanded(
                        child: _LineChoice(
                          dashed: dashed,
                          selected: look.dashed == dashed,
                          onTap: () => onChanged(look.copyWith(dashed: dashed)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (kind.closed) ...[
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(vertical: 8),
            color: EncoreColors.divider,
          ),
          OptionColorLine(
            label: l10n.annotationTextFill,
            colors: penColors,
            selected: look.fill,
            none: l10n.annotationShapeNoFill,
            onPick: (c) => onChanged(
              look.copyWith(
                fill: () => c,
                // Something has to draw: without a fill, the outline.
                color: c == null && look.color == null
                    ? () => ShapeLook.starting(kind).color
                    : null,
              ),
            ),
            custom: l10n.colorPickerOpen,
            customOpen: fillPickerOpen,
            onCustom: onFillPicker,
          ),
          if (filled)
            opacity(
              l10n.annotationShapeFillOpacity,
              look.fillOpacity,
              (v) => onChanged(look.copyWith(fillOpacity: v)),
            ),
        ],
      ],
    );
  }
}

/// [child] grayed out and out of reach while [faded].
class _Faded extends StatelessWidget {
  const _Faded({required this.faded, required this.child});

  final bool faded;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    excluding: faded,
    child: ExcludeSemantics(
      excluding: faded,
      child: IgnorePointer(
        ignoring: faded,
        child: Opacity(opacity: faded ? 0.4 : 1, child: child),
      ),
    ),
  );
}

/// Solid or dashed, shown as a short line.
class _LineChoice extends StatelessWidget {
  const _LineChoice({
    required this.dashed,
    required this.selected,
    required this.onTap,
  });

  final bool dashed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: Tap(
      onTap: onTap,
      radius: 8,
      tooltip: dashed
          ? context.l10n.annotationShapeDashed
          : context.l10n.annotationShapeSolid,
      selected: selected,
      color: selected ? EncoreColors.amber : EncoreColors.fillRaised,
      child: Center(
        child: CustomPaint(
          size: const Size(34, 8),
          painter: _LinePainter(
            dashed: dashed,
            color: selected ? EncoreColors.ink : Colors.white,
          ),
        ),
      ),
    ),
  );
}

class _LinePainter extends CustomPainter {
  const _LinePainter({required this.dashed, required this.color});

  final bool dashed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(2, y), Offset(size.width - 2, y), paint);
      return;
    }
    for (var x = 2.0; x < size.width - 2; x += 12) {
      canvas.drawLine(Offset(x, y), Offset(x + 6, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.dashed != dashed || old.color != color;
}
