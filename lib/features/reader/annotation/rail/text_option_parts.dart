import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../drawing_presets.dart';
import '../ink/ink_model.dart';
import '../ink/ink_paint_parts.dart';
import 'option_parts.dart';
import 'text_look.dart';

/// "Aa" in [look], on a scrap of paper: the face, weight, slant, color,
/// opacity, fill and border a note will get.
class TextLookPreview extends StatelessWidget {
  const TextLookPreview({required this.look, super.key});

  final TextLook look;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: context.l10n.annotationTextPreview,
    child: Container(
      height: 64,
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF7F0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: CustomPaint(painter: _PreviewPainter(look), size: Size.infinite),
    ),
  );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.look);

  final TextLook look;

  @override
  void paint(Canvas canvas, Size size) {
    // Any size reads at the same scale here; the slider says how big.
    const shown = 30.0;
    final item = InkItem(
      kind: InkKind.text,
      layer: 0,
      color: look.color,
      width: shown,
      opacity: look.opacity,
      points: const [Offset.zero],
      text: 'Aa',
      style: look
          .copyWith(autoSize: true, borderWidth: look.borderWidth.clamp(1, 4))
          .style(),
    );
    final box = item.boundsOn(1);
    final at = Offset(
      (size.width - box.width * 800) / 2,
      (size.height - box.height * 800) / 2,
    );
    final c = item.color.withValues(alpha: item.color.a * item.opacity);
    paintText(canvas, at, item, c, 1);
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => old.look != look;
}

/// Left, centre and right alignment, [align] lit.
class TextAlignButtons extends StatelessWidget {
  const TextAlignButtons({
    required this.align,
    required this.onPick,
    super.key,
  });

  final InkAlign align;
  final ValueChanged<InkAlign> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        for (final (a, icon, label) in [
          (InkAlign.left, TablerIcons.align_left, l10n.annotationTextAlignLeft),
          (
            InkAlign.center,
            TablerIcons.align_center,
            l10n.annotationTextAlignCenter,
          ),
          (
            InkAlign.right,
            TablerIcons.align_right,
            l10n.annotationTextAlignRight,
          ),
        ])
          Semantics(
            selected: a == align,
            button: true,
            label: label,
            child: Tooltip(
              message: label,
              child: SizedBox.square(
                dimension: 32,
                child: Tap(
                  onTap: () => onPick(a),
                  radius: 8,
                  color: a == align
                      ? EncoreColors.amber
                      : EncoreColors.white(0.07),
                  child: Center(
                    child: AppIcon(
                      icon,
                      size: 16,
                      color: a == align ? EncoreColors.ink : Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The border: on or off, then its width and color.
class TextBorderOptions extends StatelessWidget {
  const TextBorderOptions({
    required this.look,
    required this.onChange,
    required this.pickerOpen,
    required this.onCustom,
    super.key,
  });

  final TextLook look;
  final ValueChanged<TextLook> onChange;
  final bool pickerOpen;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final l = look;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        OptionChip(
          label: l10n.annotationTextBorder,
          on: l.border,
          onTap: () => onChange(l.copyWith(border: !l.border)),
        ),
        if (l.border) ...[
          const SizedBox(height: 4),
          OptionSlider(
            label: l10n.annotationTextBorderWidth,
            value: l.borderWidth,
            min: TextLook.borderWidths.min,
            max: TextLook.borderWidths.max,
            curved: false,
            onChanged: (v) => onChange(l.copyWith(borderWidth: v)),
          ),
          OptionColors(
            colors: penColors,
            selected: l.borderColor,
            onPick: (c) => onChange(l.copyWith(borderColor: c)),
            custom: l10n.colorPickerOpen,
            customOpen: pickerOpen,
            onCustom: onCustom,
          ),
        ],
      ],
    );
  }
}

/// Saved looks, each a chip in its own face and color: a tap gives the
/// text that look, a long press offers to remove it; the last chip saves
/// the look showing.
class TextFavourites extends StatelessWidget {
  const TextFavourites({
    required this.favourites,
    required this.current,
    required this.onPick,
    required this.onSave,
    required this.onRemove,
    super.key,
  });

  final List<TextFavourite> favourites;
  final TextLook current;
  final ValueChanged<TextLook> onPick;
  final VoidCallback onSave;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OptionLabel(l10n.annotationTextFavourites),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, f) in favourites.indexed)
              Tooltip(
                message: l10n.annotationTextFavouriteRemoveHint,
                child: GestureDetector(
                  onLongPress: () => onRemove(i),
                  child: OptionChip(
                    label: f.name,
                    on: f.look == current,
                    onTap: () => onPick(f.look),
                  ),
                ),
              ),
            Tap(
              onTap: onSave,
              radius: 8,
              color: EncoreColors.white(0.07),
              child: SizedBox(
                height: 32,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      const AppIcon(
                        TablerIcons.plus,
                        size: 14,
                        color: Colors.white,
                      ),
                      Text(
                        l10n.annotationTextFavouriteSave,
                        style: EncoreText.sans(
                          size: 12.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
