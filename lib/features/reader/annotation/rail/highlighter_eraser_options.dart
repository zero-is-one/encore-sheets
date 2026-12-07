import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../toolbar_parts.dart';
import 'option_parts.dart';
import 'tool_settings.dart';

/// The Highlighter's options: color, what a drag makes (freeform, a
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
        OptionLabel(l10n.annotationOptionColor),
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
