import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../drawing_presets.dart';
import '../ink/ink_style.dart';
import '../ink/ink_text_metrics.dart';
import 'option_parts.dart';
import 'text_format_bar.dart';
import 'text_look.dart';
import 'text_option_parts.dart';

/// What the color picker in a popover is choosing.
enum TextColorTarget { text, fill, border }

/// What popover [pop] of the format bar holds, for [look]: the fonts, the
/// size slider, alignment, text color and opacity, fill, border, line
/// spacing and box, or saved looks. Its custom swatches call [onCustom].
class TextFormatPopover extends StatelessWidget {
  const TextFormatPopover({
    required this.pop,
    required this.look,
    required this.onChange,
    required this.onCustom,
    required this.favourites,
    required this.onSaveLook,
    required this.onRemoveLook,
    required this.onClose,
    super.key,
  });

  final TextFormatPop pop;
  final TextLook look;
  final ValueChanged<TextLook> onChange;
  final ValueChanged<TextColorTarget> onCustom;
  final List<TextFavourite> favourites;
  final VoidCallback onSaveLook;
  final ValueChanged<int> onRemoveLook;

  /// Closes the popover: picking a font, an alignment, a fill or a saved
  /// look does.
  final VoidCallback onClose;

  /// The popovers' width (alignment's is its own).
  static const width = 300.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final l = look;
    final body = switch (pop) {
      TextFormatPop.font => _Fonts(
        font: l.font,
        onPick: (f) {
          onChange(l.copyWith(font: f));
          onClose();
        },
      ),
      TextFormatPop.size => OptionSlider(
        label: l10n.annotationOptionSize,
        value: l.size,
        min: TextLook.sizes.min,
        max: TextLook.sizes.max,
        onChanged: (v) => onChange(l.copyWith(size: v)),
      ),
      TextFormatPop.align => TextAlignButtons(
        align: l.align,
        onPick: (a) {
          onChange(l.copyWith(align: a));
          onClose();
        },
      ),
      TextFormatPop.color => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OptionColors(
            colors: penColors,
            selected: l.color,
            onPick: (c) => onChange(l.copyWith(color: c ?? l.color)),
            custom: l10n.colorPickerOpen,
            onCustom: () => onCustom(TextColorTarget.text),
          ),
          OptionSlider(
            label: l10n.annotationOptionOpacity,
            value: l.opacity,
            min: 0.01,
            max: 1,
            step: 0.01,
            percent: true,
            curved: false,
            onChanged: (v) => onChange(l.copyWith(opacity: v)),
          ),
        ],
      ),
      TextFormatPop.fill => OptionColors(
        colors: TextLook.fills,
        selected: l.fill,
        none: l10n.commonNone,
        onPick: (c) {
          onChange(l.copyWith(fill: () => c));
          onClose();
        },
        custom: l10n.colorPickerOpen,
        onCustom: () => onCustom(TextColorTarget.fill),
      ),
      TextFormatPop.border => TextBorderOptions(
        look: l,
        onChange: onChange,
        pickerOpen: false,
        onCustom: () => onCustom(TextColorTarget.border),
      ),
      TextFormatPop.more => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OptionSlider(
            label: l10n.annotationTextLineSpacing,
            value: l.lineSpacing,
            min: TextLook.lineSpacings.min,
            max: TextLook.lineSpacings.max,
            step: 0.05,
            curved: false,
            onChanged: (v) => onChange(l.copyWith(lineSpacing: v)),
          ),
          OptionLabel(l10n.annotationTextBox),
          OptionChoices(
            labels: [
              l10n.annotationTextAutoSize,
              l10n.annotationTextFit,
              l10n.annotationTextWrap,
            ],
            selected: l.autoSize ? 0 : (l.wrap ? 2 : 1),
            onSelect: (i) => onChange(
              l.copyWith(autoSize: i == 0, wrap: i == 0 ? null : i == 2),
            ),
          ),
        ],
      ),
      TextFormatPop.looks => TextFavourites(
        favourites: favourites,
        current: l,
        onPick: (look) {
          onChange(look);
          onClose();
        },
        onSave: onSaveLook,
        onRemove: onRemoveLook,
      ),
    };
    if (pop == TextFormatPop.align) return body;
    return SizedBox(width: width, child: body);
  }
}

/// The note fonts, two to a row, each in its own face; [font] lit.
class _Fonts extends StatelessWidget {
  const _Fonts({required this.font, required this.onPick});

  final String font;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
      for (final f in inkFonts)
        Semantics(
          selected: f == font,
          button: true,
          child: SizedBox(
            width: (TextFormatPopover.width - 4) / 2,
            height: 38,
            child: Tap(
              onTap: () => onPick(f),
              radius: 9,
              color: f == font
                  ? EncoreColors.amber.withValues(alpha: 0.16)
                  : EncoreColors.white(0.05),
              border: Border.all(
                color: f == font ? EncoreColors.amber : Colors.transparent,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    f,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: inkTextStyle(17, Colors.white, InkStyle(font: f)),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
