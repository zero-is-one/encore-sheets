import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../annotation_session.dart';
import '../color/color_picker.dart';
import '../drawing_presets.dart';
import '../toolbar_parts.dart';
import 'option_parts.dart';
import 'pen_option_parts.dart';
import 'rail_prefs.dart';
import 'tool_settings.dart';

/// The Pencil's options: the pen as it draws (its name, and a button to
/// edit or save it), the saved pens (tap one to use it, hold it to edit
/// it, + makes a new one), color, size 1–100 and opacity, and a Stroke
/// section that folds out smoothing, pressure and dashes. The last color
/// swatch opens the color picker beside the options, on the side away from
/// the rail (under them in a narrow window). Shapes are drawn with this
/// pen too.
class PenOptions extends StatelessWidget {
  const PenOptions({required this.session, super.key});

  final AnnotationSession session;

  /// The options' width, and the gap before the picker.
  static const _width = 324.0;
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final t = ToolSettings.shared;
    // Changing the pen by hand leaves the saved pen it came from.
    void change(VoidCallback c) {
      t.set(c);
      s.update(() => s.preset = null);
    }

    final options = OptionsPanel(
      children: [
        PenHeader(session: s),
        OptionLabel(l10n.annotationPens),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (i, p) in AnnotationSession.presets.indexed)
              Tooltip(
                message: l10n.penHoldToEdit(p.name),
                child: PresetSwatch(
                  preset: p,
                  selected: s.preset == i,
                  onTap: () => s.usePreset(i),
                  onLongPress: () => s.update(() => s.editingPen = i),
                ),
              ),
            ToolbarButton(
              icon: TablerIcons.plus,
              tooltip: l10n.penNew,
              color: EncoreColors.amber,
              onTap: () => s.update(() => s.editingPen = -1),
            ),
          ],
        ),
        OptionLabel(l10n.annotationOptionColor),
        OptionColors(
          colors: penColors,
          selected: t.penColor,
          onPick: (c) => change(() => t.penColor = c ?? t.penColor),
          custom: l10n.colorPickerOpen,
          customOpen: s.colorPickerOpen,
          onCustom: () => s.update(() {
            s.colorPickerOpen = !s.colorPickerOpen;
            s.onPickColor = null;
          }),
        ),
        const SizedBox(height: 6),
        OptionSlider(
          label: l10n.annotationOptionSize,
          value: t.penSize,
          min: ToolSettings.penSizes.min,
          max: ToolSettings.penSizes.max,
          onChanged: (v) => change(() => t.penSize = v),
        ),
        OptionSlider(
          label: l10n.annotationOptionOpacity,
          value: t.penOpacity,
          min: 0.1,
          max: 1,
          step: 0.05,
          percent: true,
          curved: false,
          onChanged: (v) => change(() => t.penOpacity = v),
        ),
        const SizedBox(height: 8),
        StrokeSection(session: s),
      ],
    );
    if (!s.colorPickerOpen) return options;

    final picker = ColorPickerPanel(
      color: t.penColor,
      onChanged: (c) => change(() => t.penColor = c),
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
