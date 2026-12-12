import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// What screen readers call [color]: the name of a ready pen, text or
/// stamp color, or "Custom color" for any other.
String colorName(AppLocalizations l10n, Color color) =>
    switch (color.toARGB32()) {
      0xFF111111 => l10n.colorNameBlack,
      0xFF9CA3AF => l10n.colorNameGray,
      0xFFDC2626 => l10n.colorNameRed,
      0xFF2563EB => l10n.colorNameBlue,
      0xFF6D5BD0 || 0xFF7C3AED => l10n.colorNamePurple,
      0xFF14B8A6 => l10n.colorNameTeal,
      0xFFFACC15 => l10n.colorNameYellow,
      0xFFF472B6 => l10n.colorNamePink,
      0xFF16A34A => l10n.colorNameGreen,
      0xFFEA580C => l10n.colorNameOrange,
      _ => l10n.colorNameCustom,
    };

/// A color choice: a 24px filled circle in a [width] x [height] tap area,
/// ringed in white with a check mark inside when [selected]. Screen readers
/// hear the color's [colorName] and whether it's selected.
class Swatch extends StatelessWidget {
  const Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
    this.width = 32,
    this.height = 32,
    super.key,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final check = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : EncoreColors.ink;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: colorName(context.l10n, color),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: width,
          height: height,
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(
                  color: selected ? Colors.white : EncoreColors.white(0.3),
                  width: selected ? 2 : 1,
                ),
              ),
              child: selected
                  ? AppIcon(TablerIcons.check, size: 14, color: check)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
