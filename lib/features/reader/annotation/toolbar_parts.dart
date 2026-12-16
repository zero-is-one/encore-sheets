import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'color/swatch.dart';
import 'rail/options_handle.dart';

/// A 40px toolbar button: an icon (or a text [label], or a drawn [glyph]
/// given the button's color), highlighted when [selected].
class ToolbarButton extends StatelessWidget {
  const ToolbarButton({
    required this.onTap,
    this.icon,
    this.label,
    this.glyph,
    this.selected = false,
    this.color,
    this.tooltip,
    this.directional = false,
    this.optionsOpen,
    super.key,
  });

  final IconData? icon;
  final String? label;
  final Widget Function(Color color)? glyph;
  final bool selected;
  final Color? color;
  final String? tooltip;

  /// Null disables the button: it turns gray
  /// ([EncoreColors.disabledText]) and does nothing.
  final VoidCallback? onTap;

  /// Mirrors [icon] in right-to-left languages (undo / redo arrows).
  final bool directional;

  /// For the tool in hand on the rail: whether its options are open. Its
  /// highlight is then a [RailHighlight], which runs to the rail's edge.
  final bool? optionsOpen;

  @override
  Widget build(BuildContext context) {
    final fg =
        color ??
        (onTap == null
            ? EncoreColors.disabledText
            : selected
            ? EncoreColors.amber
            : Colors.white);
    final open = optionsOpen;
    final tap = Tap(
      onTap: onTap,
      radius: 10,
      tooltip: tooltip,
      // Only a lit one says so: undo or delete aren't choices.
      selected: selected ? true : null,
      color: selected && open == null
          ? EncoreColors.amber.withValues(alpha: 0.16)
          : Colors.transparent,
      child: Center(
        child: glyph != null
            ? glyph!(fg)
            : label != null
            ? Text(
                label!,
                style: EncoreText.serif(
                  size: TextSize.headline,
                  height: 1,
                  color: fg,
                ),
              )
            : AppIcon(icon!, size: 16, color: fg, directional: directional),
      ),
    );
    final button = SizedBox.square(
      dimension: 40,
      child: open == null
          ? tap
          : RailHighlight(open: open, radius: 10, child: tap),
    );
    return HitArea(child: button);
  }
}

/// A labelled 40px-high button: plain (ghost), or amber when
/// [primary] (Done).
class ToolbarPill extends StatelessWidget {
  const ToolbarPill({
    required this.label,
    required this.onTap,
    this.icon,
    this.primary = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? EncoreColors.ink : Colors.white;
    return SizedBox(
      height: 40,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: primary ? EncoreColors.amber : EncoreColors.fillRaised,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: EncoreText.sans(weight: FontWeight.w600, color: fg),
              ),
              if (icon != null) ...[
                const SizedBox(width: 6),
                AppIcon(icon!, size: 14, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A quick color choice on a toolbar: a [Swatch] 40px high, with a check
/// mark when [selected].
class ColorDot extends StatelessWidget {
  const ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HitArea(
    child: Swatch(color: color, selected: selected, onTap: onTap, height: 40),
  );
}

/// Thin vertical rule between toolbar groups.
class ToolbarDivider extends StatelessWidget {
  const ToolbarDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 6),
    color: EncoreColors.fillActive,
  );
}
