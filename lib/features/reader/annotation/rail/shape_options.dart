import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import '../drawing_presets.dart';
import '../toolbar_parts.dart';
import 'option_controls.dart';
import 'option_parts.dart';
import 'rail_prefs.dart';
import 'shape_glyph.dart';
import 'tool_settings.dart';

/// The Shapes tool's options: the chosen shape's name with the sliders
/// button (top right) that shows or hides the tray, a palette of shapes
/// under Lines, Outlines and Music, then the tray: the shapes' own stroke
/// size, opacity and color. The last color swatch opens the color picker
/// beside the options, as the pen's does.
class ShapeOptions extends StatelessWidget {
  const ShapeOptions({required this.session, super.key});

  final AnnotationSession session;

  /// As wide as the stamps card.
  static const _width = 340.0;
  static const _gap = 10.0;

  /// [v] to the half point, without a trailing ".0".
  static String _size(double v) {
    final r = (v * 2).round() / 2;
    return r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final t = ToolSettings.shared;

    final options = OptionsPanel(
      width: _width - 24,
      children: [
        SizedBox(
          height: 40,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.shape.label(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.subhead,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              ToolbarButton(
                icon: TablerIcons.adjustments_horizontal,
                tooltip: l10n.annotationShapeSettings,
                selected: t.shapeTrayOpen,
                onTap: () {
                  // Closing the tray also closes its color picker.
                  if (s.colorPickerOpen) {
                    s.update(() {
                      s.colorPickerOpen = false;
                      s.onPickColor = null;
                    });
                  }
                  t.set(() => t.shapeTrayOpen = !t.shapeTrayOpen);
                },
              ),
            ],
          ),
        ),
        for (final g in ShapeGroup.values) ...[
          OptionLabel(g.label(l10n)),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final k in ShapeKind.values)
                if (k.group == g)
                  ShapeTile(
                    kind: k,
                    label: k.label(l10n),
                    selected: s.shape == k,
                    // Picked, the panel closes for drawing it.
                    onTap: () => s.update(() {
                      s.shape = k;
                      s.optionsOpen = false;
                    }),
                  ),
            ],
          ),
        ],
        if (t.shapeTrayOpen)
          OptionTray(
            children: [
              OptionStepSlider(
                label: l10n.annotationOptionSize,
                value: t.shapeSize,
                min: ToolSettings.shapeSizes.min,
                max: ToolSettings.shapeSizes.max,
                step: 0.5,
                shown: _size(t.shapeSize),
                onChanged: (v) => t.set(() => t.shapeSize = v),
              ),
              OptionStepSlider(
                label: l10n.annotationOptionOpacity,
                value: t.shapeOpacity,
                min: ToolSettings.shapeOpacities.min,
                max: ToolSettings.shapeOpacities.max,
                step: 0.1,
                shown: '${(t.shapeOpacity * 100).round()}%',
                onChanged: (v) => t.set(() => t.shapeOpacity = v),
              ),
              OptionColorLine(
                label: l10n.annotationOptionColor,
                colors: penColors,
                selected: t.shapeColor,
                onPick: (c) => t.set(() => t.shapeColor = c ?? t.shapeColor),
                custom: l10n.colorPickerOpen,
                customOpen: s.colorPickerOpen,
                onCustom: () => s.update(() {
                  s.colorPickerOpen = !s.colorPickerOpen;
                  s.onPickColor = null;
                }),
              ),
            ],
          ),
      ],
    );
    if (!s.colorPickerOpen) return options;

    final picker = ColorPickerPanel(
      color: t.shapeColor,
      onChanged: (c) => t.set(() => t.shapeColor = c),
      session: s,
    );
    final right = RailPrefs.shared.right;
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < _width + _gap + 280) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: right
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              options,
              const SizedBox(height: _gap),
              picker,
            ],
          );
        }
        const gap = SizedBox(width: _gap);
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          textDirection: TextDirection.ltr,
          children: right ? [picker, gap, options] : [options, gap, picker],
        );
      },
    );
  }
}

/// One shape in the palette: its drawing over its name, lit amber when
/// [selected].
class ShapeTile extends StatelessWidget {
  const ShapeTile({
    required this.kind,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final ShapeKind kind;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Four to a row in the options' 316-wide column.
  static const _size = Size(75, 56);

  @override
  Widget build(BuildContext context) {
    final fg = selected ? EncoreColors.amber : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: SizedBox.fromSize(
        size: _size,
        child: Tap(
          onTap: onTap,
          radius: 10,
          color: selected
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : EncoreColors.fill,
          border: Border.all(
            color: selected
                ? EncoreColors.amber.withValues(alpha: 0.55)
                : Colors.transparent,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ShapeGlyph(kind: kind, color: fg),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      weight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
