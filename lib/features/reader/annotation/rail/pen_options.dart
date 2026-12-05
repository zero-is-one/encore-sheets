import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import '../pen_editor.dart';
import '../toolbar_parts.dart';
import 'option_parts.dart';
import 'tool_settings.dart';

/// The Pencil's options: colour, the saved pens (hold one to edit it; +
/// makes a new one), size 1–100, opacity, smoothing, pressure and dashes.
/// Shapes are drawn with this pen too.
class PenOptions extends StatelessWidget {
  const PenOptions({required this.session, super.key});

  final AnnotationSession session;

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

    return OptionsPanel(
      children: [
        OptionLabel(l10n.annotationOptionColour),
        OptionColors(
          colors: PenEditor.colors,
          selected: t.penColor,
          onPick: (c) => change(() => t.penColor = c ?? t.penColor),
        ),
        OptionLabel(l10n.annotationSavedPens),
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
    );
  }
}

/// The Highlighter's options: colour, what a drag makes (freeform, a
/// rectangle or a straight line) and size 1–200.
class HighlighterOptions extends StatelessWidget {
  const HighlighterOptions({required this.settings, super.key});

  final ToolSettings settings;

  static const colors = [
    Color(0xFFFACC15),
    Color(0xFF4ADE80),
    Color(0xFFF472B6),
    Color(0xFF60A5FA),
    Color(0xFFFB923C),
    Color(0xFFC084FC),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = settings;
    return OptionsPanel(
      children: [
        OptionLabel(l10n.annotationOptionColour),
        OptionColors(
          colors: colors,
          selected: t.markerColor,
          onPick: (c) => t.set(() => t.markerColor = c ?? t.markerColor),
        ),
        const SizedBox(height: 8),
        OptionChoices(
          labels: [for (final m in HighlightShape.values) m.label(l10n)],
          selected: t.markerShape.index,
          onSelect: (i) =>
              t.set(() => t.markerShape = HighlightShape.values[i]),
        ),
        const SizedBox(height: 6),
        OptionSlider(
          label: l10n.annotationOptionSize,
          value: t.markerSize,
          min: ToolSettings.markerSizes.min,
          max: ToolSettings.markerSizes.max,
          onChanged: (v) => t.set(() => t.markerSize = v),
        ),
      ],
    );
  }
}

/// The Eraser's options: drag across, draw a box or tap, and Clear page.
class EraserOptions extends StatelessWidget {
  const EraserOptions({
    required this.settings,
    required this.onClearPage,
    super.key,
  });

  final ToolSettings settings;

  final VoidCallback onClearPage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = settings;
    return OptionsPanel(
      children: [
        OptionChoices(
          labels: [for (final m in EraseMode.values) m.label(l10n)],
          selected: t.erase.index,
          onSelect: (i) => t.set(() => t.erase = EraseMode.values[i]),
        ),
        OptionHint(switch (t.erase) {
          EraseMode.drag => l10n.annotationEraseDragHint,
          EraseMode.box => l10n.annotationEraseBoxHint,
          EraseMode.tap => l10n.annotationEraseTapHint,
        }),
        const SizedBox(height: 10),
        ToolbarPill(label: l10n.annotationClearPage, onTap: onClearPage),
      ],
    );
  }
}
