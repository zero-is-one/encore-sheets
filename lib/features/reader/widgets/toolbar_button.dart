import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Text style of a labeled toolbar button.
TextStyle get toolbarLabelStyle => EncoreText.sans(
  size: 13,
  weight: FontWeight.w500,
  color: EncoreColors.white(0.9),
);

/// Foreground of a toolbar button: amber while its popover is open (or it
/// [lit] a running tool), else white.
Color toolbarForeground({required bool active, bool lit = false}) =>
    active || lit ? EncoreColors.amber : EncoreColors.white(0.9);

/// Background of a toolbar button. [pill] buttons keep a soft fill at rest;
/// icon buttons are bare until open or [lit].
Color toolbarFill({required bool active, bool lit = false, bool pill = false}) {
  if (active && lit) return EncoreColors.amber.withValues(alpha: 0.26);
  if (active || lit) return EncoreColors.amber.withValues(alpha: 0.15);
  return pill ? EncoreColors.white(0.08) : Colors.transparent;
}

/// The amber outline that marks a button whose popover is open. An
/// [outlined] button (one that switches the reader into a mode, not one that
/// opens a list) keeps a faint outline at rest.
Border toolbarBorder({required bool active, bool outlined = false}) =>
    Border.all(
      color: active
          ? EncoreColors.amber.withValues(alpha: 0.45)
          : outlined
          ? EncoreColors.white(0.28)
          : Colors.transparent,
    );

/// A thin upright line between groups of toolbar buttons.
class ToolbarDivider extends StatelessWidget {
  const ToolbarDivider({super.key});

  /// Its width, for working out whether labels fit.
  static const width = 1.0;

  @override
  Widget build(BuildContext context) =>
      Container(width: width, height: 20, color: EncoreColors.white(0.14));
}

/// Width a [ToolbarButton] pill needs for [label] at the device's text size:
/// padding, icon, gap, text, padding, and the 1px border each side.
double toolbarPillWidth(BuildContext context, String label) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: toolbarLabelStyle),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return 12 + 16 + 7 + width + 12 + 2;
}

/// A toolbar button: a 40×40 icon, or an icon and a [label] on a soft pill.
/// [tooltip] names an icon-only button on hover and long-press. While its
/// popover is [active] it turns amber.
class ToolbarButton extends StatelessWidget {
  const ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
    this.active = false,
    this.outlined = false,
    this.size = 16,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final String? label;
  final bool active;

  /// It switches the reader into a mode (Annotate): drawn with an outline
  /// and no fill, so it doesn't read as one more list.
  final bool outlined;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fg = active ? EncoreColors.amber : EncoreColors.white(0.85);
    final glyph = AppIcon(icon, size: size, color: fg);
    final text = label;
    if (text == null) {
      return Tooltip(
        message: tooltip,
        child: SizedBox.square(
          dimension: 40,
          child: Tap(
            onTap: onTap,
            radius: 8,
            color: toolbarFill(active: active),
            border: toolbarBorder(active: active, outlined: outlined),
            child: Center(child: glyph),
          ),
        ),
      );
    }
    // A labeled button already says what it is.
    return ToolbarPill(
      active: active,
      outlined: outlined,
      onTap: onTap,
      leading: glyph,
      label: Text(
        text,
        style: toolbarLabelStyle.copyWith(
          color: toolbarForeground(active: active),
        ),
      ),
    );
  }
}

/// The pill shape of a labeled toolbar button: [leading], then [label].
class ToolbarPill extends StatelessWidget {
  const ToolbarPill({
    required this.leading,
    required this.label,
    required this.active,
    required this.onTap,
    this.lit = false,
    this.outlined = false,
    super.key,
  });

  final Widget leading;
  final Widget label;

  /// See [ToolbarButton.outlined].
  final bool outlined;

  /// Its popover is open.
  final bool active;

  /// A tool behind it is running (the metronome, a track).
  final bool lit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: toolbarFill(active: active, lit: lit, pill: !outlined),
        border: toolbarBorder(active: active, outlined: outlined),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              SizedBox.square(dimension: 16, child: Center(child: leading)),
              label,
            ],
          ),
        ),
      ),
    );
  }
}
