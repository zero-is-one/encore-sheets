import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'color/swatch.dart';
import 'rail/rail_prefs.dart';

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
    this.hasOptions = false,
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

  /// Marks the corner with an [OptionsCue]: tapping it again shows options.
  final bool hasOptions;

  @override
  Widget build(BuildContext context) {
    final fg =
        color ??
        (onTap == null
            ? EncoreColors.disabledText
            : selected
            ? EncoreColors.amber
            : Colors.white);
    final button = SizedBox.square(
      dimension: 40,
      child: Tap(
        onTap: onTap,
        radius: 10,
        tooltip: tooltip,
        // Only a lit one says so: undo or delete aren't choices.
        selected: selected ? true : null,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: Stack(
          children: [
            Center(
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
                  : AppIcon(
                      icon!,
                      size: 16,
                      color: fg,
                      directional: directional,
                    ),
            ),
            if (hasOptions) OptionsCue(color: fg),
          ],
        ),
      ),
    );
    return HitArea(child: button);
  }
}

/// A small triangle in a rail button's bottom corner, in [color]: the
/// chosen tool or pen has options, shown by tapping it again. It sits on
/// the side the options panel opens and points that way
/// ([RailPrefs.toPage]). Like the panel's, the side is on screen, whatever
/// the reading direction.
class OptionsCue extends StatelessWidget {
  const OptionsCue({required this.color, super.key});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final to = RailPrefs.shared.toPage;
    final flat = axisDirectionToAxis(to) == Axis.vertical;
    return Positioned(
      left: to == AxisDirection.left ? 3 : null,
      right: switch (to) {
        AxisDirection.left => null,
        AxisDirection.right => 3,
        _ => 4,
      },
      top: to == AxisDirection.up ? 3 : null,
      bottom: switch (to) {
        AxisDirection.up => null,
        AxisDirection.down => 3,
        _ => 4,
      },
      child: ExcludeSemantics(
        child: CustomPaint(
          size: flat ? const Size(6, 4) : const Size(4, 6),
          painter: _ArrowPainter(color: color, to: to),
        ),
      ),
    );
  }
}

/// A solid triangle pointing [to].
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.color, required this.to});

  final Color color;
  final AxisDirection to;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final corners = switch (to) {
      AxisDirection.left => [Offset(w, 0), Offset(0, h / 2), Offset(w, h)],
      AxisDirection.right => [Offset.zero, Offset(w, h / 2), Offset(0, h)],
      AxisDirection.up => [Offset(0, h), Offset(w / 2, 0), Offset(w, h)],
      AxisDirection.down => [Offset.zero, Offset(w / 2, h), Offset(w, 0)],
    };
    canvas.drawPath(Path()..addPolygon(corners, true), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color || old.to != to;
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
