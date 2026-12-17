import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import '../ink/ink_model.dart';
import 'option_parts.dart';
import 'text_look.dart';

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
                      : EncoreColors.fillRaised,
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
    required this.session,
    super.key,
  });

  final TextLook look;
  final ValueChanged<TextLook> onChange;

  /// For the color picker's Pick from page.
  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final l = look;
    return Column(
      mainAxisSize: MainAxisSize.min,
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
            onCustom: (c) => onChange(l.copyWith(borderColor: c)),
            session: session,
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
      mainAxisSize: MainAxisSize.min,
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
              color: EncoreColors.fillRaised,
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
                          size: TextSize.footnote,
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
