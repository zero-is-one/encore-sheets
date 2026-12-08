import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import '../drawing_presets.dart';
import 'option_parts.dart';
import 'rail_prefs.dart';
import 'shape_glyph.dart';
import 'tool_settings.dart';

/// The Shapes tool's options: the chosen shape's name, a palette of
/// shapes under Lines, Outlines and Music, and the shapes' own color.
/// Shapes are drawn at the pen's size. The last color swatch opens the
/// color picker beside the options, as the pen's does.
class ShapeOptions extends StatelessWidget {
  const ShapeOptions({required this.session, super.key});

  final AnnotationSession session;

  static const _width = 324.0;
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final t = ToolSettings.shared;

    final options = OptionsPanel(
      children: [
        SizedBox(
          height: 36,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              s.shape.label(l10n),
              style: EncoreText.sans(size: 15, weight: FontWeight.w600),
            ),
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
        OptionLabel(l10n.annotationOptionColor),
        OptionColors(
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
        OptionHint(l10n.annotationShapesPenSizeHint),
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

  /// Four to a row in the options' 276-wide column.
  static const _size = Size(65, 56);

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
              : EncoreColors.white(0.05),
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
                      size: 10.5,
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
