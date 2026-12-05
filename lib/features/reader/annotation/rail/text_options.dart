import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../ink/ink_style.dart';
import '../ink/ink_text_metrics.dart';
import '../pen_editor.dart';
import 'option_parts.dart';
import 'tool_settings.dart';

/// The Text tool's options: colour, ten fonts, bold and italic, size
/// 1–350, fill, border, line spacing and auto-size.
class TextOptions extends StatelessWidget {
  const TextOptions({required this.settings, super.key});

  final ToolSettings settings;

  /// Fills: light tints that keep dark text readable, and white.
  static const fills = [
    Color(0xFFFFFFFF),
    Color(0xFFFEF3C7),
    Color(0xFFDCFCE7),
    Color(0xFFDBEAFE),
    Color(0xFFFCE7F3),
    Color(0xFFE5E7EB),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = settings;
    return OptionsPanel(
      children: [
        OptionLabel(l10n.annotationOptionColour),
        OptionColors(
          colors: PenEditor.colors,
          selected: t.textColor,
          onPick: (c) => t.set(() => t.textColor = c ?? t.textColor),
        ),
        OptionLabel(l10n.annotationTextFont),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in inkFonts)
              OptionChip(
                label: f,
                on: t.font == f,
                style: inkTextStyle(15, Colors.white, InkStyle(font: f)),
                onTap: () => t.set(() => t.font = f),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            OptionChip(
              label: l10n.annotationTextBold,
              on: t.bold,
              onTap: () => t.set(() => t.bold = !t.bold),
            ),
            OptionChip(
              label: l10n.annotationTextItalic,
              on: t.italic,
              onTap: () => t.set(() => t.italic = !t.italic),
            ),
            OptionChip(
              label: l10n.annotationTextBorder,
              on: t.textBorder,
              onTap: () => t.set(() => t.textBorder = !t.textBorder),
            ),
            OptionChip(
              label: l10n.annotationTextAutoSize,
              on: t.autoSize,
              onTap: () => t.set(() => t.autoSize = !t.autoSize),
            ),
          ],
        ),
        const SizedBox(height: 6),
        OptionSlider(
          label: l10n.annotationOptionSize,
          value: t.textSize,
          min: ToolSettings.textSizes.min,
          max: ToolSettings.textSizes.max,
          onChanged: (v) => t.set(() => t.textSize = v),
        ),
        OptionSlider(
          label: l10n.annotationTextLineSpacing,
          value: t.lineSpacing,
          min: ToolSettings.lineSpacings.min,
          max: ToolSettings.lineSpacings.max,
          step: 0.1,
          curved: false,
          onChanged: (v) => t.set(() => t.lineSpacing = v),
        ),
        OptionLabel(l10n.annotationTextFill),
        OptionColors(
          colors: fills,
          selected: t.textFill,
          none: l10n.commonNone,
          onPick: (c) => t.set(() => t.textFill = c),
        ),
        OptionHint(
          t.autoSize ? l10n.annotationTextHint : l10n.annotationTextBoxHint,
        ),
      ],
    );
  }
}
