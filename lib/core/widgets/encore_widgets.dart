import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'focus_ring.dart';
import 'hit_area.dart';

export 'dashed_box.dart';
export 'focus_ring.dart';
export 'hit_area.dart';

/// Tabler icon ([TablerIcons]) with the design's sizing defaults. [size] is
/// the visual size: Tabler glyphs sit inside padding on a 24-unit grid, so
/// they're drawn 20% larger to fill it.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    this.size = 14,
    this.color,
    this.directional = false,
    super.key,
  });

  final IconData icon;
  final double size;
  final Color? color;

  /// Mirrors the icon in right-to-left languages: for chevrons and arrows
  /// that point along the reading direction of the interface (back,
  /// disclosure, "next" in a list). Never for page turns: scores read
  /// left to right in every language.
  final bool directional;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(icon, size: size * 1.2, color: color);
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    return directional && rtl
        ? Transform.flip(flipX: true, child: glyph)
        : glyph;
  }
}

/// Dark frosted panel used for popovers, menus, sheets and floating bars.
class FrostedPanel extends StatelessWidget {
  const FrostedPanel({
    required this.child,
    this.radius = 16,
    this.padding = const EdgeInsets.all(8),
    this.width,
    this.opacity = 0.95,
    this.borderColor,
    super.key,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double opacity;

  /// Edge color (default: a faint white hairline).
  final Color? borderColor;

  /// No blur behind it: at this [opacity] a blur barely shows, yet it was
  /// worked out again every frame anything under the panel moved. Half of
  /// what showed through is filled instead, and the shadow is tighter
  /// (cheaper to draw) while it still lifts the panel off the page.
  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return Container(
      width: width,
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: const [
          BoxShadow(
            color: EncoreColors.shadow,
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: Container(
          // Room for the edge: a foreground border takes none itself.
          padding: padding.add(const EdgeInsets.all(1)),
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 1 - (1 - opacity) / 2),
            borderRadius: shape,
          ),
          // Over the child: a filled child (a list's header) is square and
          // would paint over the edge where it curves at the corners.
          foregroundDecoration: BoxDecoration(
            borderRadius: shape,
            border:Border.all(color: borderColor ?? EncoreColors.border),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Rounded tappable surface with an ink response clipped to its shape.
///
/// With no [onTap] (and no [onLongPress]) it is disabled: no ripple, no
/// hover, and screen readers hear it as a dimmed button. It still swallows
/// taps so they don't fall through to what's underneath. Callers draw
/// their own disabled look (see [EncoreColors.disabledText]).
///
/// Focused from the keyboard it shows a [FocusRing] that follows [radius].
///
/// An icon-only Tap needs a name: give [tooltip] (shown on hover or long
/// press, and read by screen readers) or at least [semanticLabel].
class Tap extends StatelessWidget {
  const Tap({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.radius = 12,
    this.color = Colors.transparent,
    this.border,
    this.minHit = kMinHit,
    this.tooltip,
    this.semanticLabel,
    this.selected,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double radius;
  final Color color;
  final BoxBorder? border;

  /// The smallest square it takes taps in, around its center, when it's
  /// drawn smaller (see [HitArea]). Its look and layout don't change.
  final double minHit;

  /// A short name shown in a [Tooltip] (hover, or long press on touch;
  /// don't combine with [onLongPress]). Screen readers read it too.
  final String? tooltip;

  /// What screen readers call it when it shows no text (and no [tooltip]
  /// says it already). Either one also marks it as a button.
  final String? semanticLabel;

  /// Tells screen readers whether it is the chosen one of a group (a lit
  /// tool, the current page); null when it isn't a choice.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final named = tooltip != null || semanticLabel != null;
    final body = Semantics(
      enabled: onTap != null || onLongPress != null,
      container: named || selected != null,
      button: named || selected != null ? true : null,
      label: semanticLabel,
      selected: selected,
      child: FocusRing(
        radius: radius,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: color,
              borderRadius: shape,
              border: border,
            ),
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: shape,
              // Keyboard focus shows the [FocusRing], not a wash.
              focusColor: Colors.transparent,
              child: child,
            ),
          ),
        ),
      ),
    );
    final tip = tooltip;
    return HitArea(
      minSize: minHit,
      child: tip == null ? body : Tooltip(message: tip, child: body),
    );
  }
}

/// Amber call-to-action button ("Import", "Resume", "Done", "Add scores").
/// With no [onTap] it's disabled and turns neutral gray
/// ([EncoreColors.disabledFill] / [EncoreColors.disabledText]), no glow.
class AmberButton extends StatelessWidget {
  const AmberButton({
    required this.label,
    this.icon,
    this.onTap,
    this.height = 48,
    this.radius = 16,
    this.fontSize = 13.5,
    this.horizontal = 16,
    this.glow = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final double radius;
  final double fontSize;
  final double horizontal;
  final bool glow;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = enabled ? EncoreColors.ink : EncoreColors.disabledText;
    return Container(
      height: height,
      width: expand ? double.infinity : null,
      decoration: glow && enabled
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40F5B841),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            )
          : null,
      child: Tap(
        onTap: onTap,
        radius: radius,
        color: enabled ? EncoreColors.amber : EncoreColors.disabledFill,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontal),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                AppIcon(icon!, size: fontSize - 1, color: fg),
                if (label.isNotEmpty) const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: fontSize,
                    weight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Translucent secondary button (white 7% with a hairline border).
/// With no [onTap] it's disabled: the same neutral gray as [AmberButton]'s
/// disabled look, border unchanged.
class SoftButton extends StatelessWidget {
  const SoftButton({
    this.label,
    this.icon,
    this.onTap,
    this.height = 48,
    this.radius = 16,
    this.fontSize = 13.5,
    this.horizontal = 16,
    this.active = false,
    this.bordered = true,
    this.tooltip,
    super.key,
  });

  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final double radius;
  final double fontSize;
  final double horizontal;
  final bool active;
  final bool bordered;

  /// Shown on hover or long press and read by screen readers; give one
  /// whenever there is no [label].
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = !enabled
        ? EncoreColors.disabledText
        : active
        ? EncoreColors.ink
        : Colors.white;
    return SizedBox(
      height: height,
      child: Tap(
        onTap: onTap,
        tooltip: tooltip,
        radius: radius,
        color: !enabled
            ? EncoreColors.disabledFill
            : active
            ? Colors.white
            : EncoreColors.fillRaised,
        border: bordered ? Border.all(color: EncoreColors.border) : null,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontal),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) AppIcon(icon!, size: fontSize - 0.5, color: fg),
              if (icon != null && label != null) const SizedBox(width: 8),
              if (label != null)
                Flexible(
                  child: Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: fontSize,
                      weight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circular icon button, always with a [tooltip].
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.size = 28,
    this.iconSize = 12,
    this.background = EncoreColors.scrimLight,
    this.foreground = Colors.white,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onTap;

  /// What it does, in a word or two ("Close", "More"): shown on hover or
  /// long press and read by screen readers. Required: the icon alone
  /// names nothing.
  final String tooltip;
  final double size;
  final double iconSize;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    // Drawn [size] big, but takes taps in a 44 × 44 square where there's
    // room around it.
    return HitArea(
      child: SizedBox.square(
        dimension: size,
        child: Tap(
          onTap: onTap,
          tooltip: tooltip,
          radius: size / 2,
          color: background,
          child: Center(
            child: AppIcon(icon, size: iconSize, color: foreground),
          ),
        ),
      ),
    );
  }
}
