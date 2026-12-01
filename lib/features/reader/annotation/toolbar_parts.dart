import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A 40px toolbar button: an icon (or a text [label]), highlighted when
/// [selected].
class ToolbarButton extends StatelessWidget {
  const ToolbarButton({
    required this.onTap,
    this.icon,
    this.label,
    this.selected = false,
    this.color,
    this.tooltip,
    this.directional = false,
    super.key,
  });

  final IconData? icon;
  final String? label;
  final bool selected;
  final Color? color;
  final String? tooltip;
  final VoidCallback onTap;

  /// Mirrors [icon] in right-to-left languages (undo / redo arrows).
  final bool directional;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? (selected ? EncoreColors.amber : Colors.white);
    final button = SizedBox.square(
      dimension: 40,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: Center(
          child: label != null
              ? Text(
                  label!,
                  style: EncoreText.serif(size: 22, height: 1, color: fg),
                )
              : AppIcon(
                  icon!,
                  size: 16,
                  color: fg,
                  directional: directional,
                ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

/// A labelled 40px-high button: "More" / "Less" (ghost) or "Done"
/// (amber, [primary]).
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
        color: primary ? EncoreColors.amber : EncoreColors.white(0.07),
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

/// A quick colour choice: a filled circle, ringed in white when [selected].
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
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 32,
        height: 40,
        child: Center(
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(
                color: selected ? Colors.white : EncoreColors.white(0.3),
                width: selected ? 2 : 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Drag handle at each end of the toolbar. Dragging it moves the toolbar
/// (see AnnotationToolbarLayer).
class ToolbarGrip extends StatelessWidget {
  const ToolbarGrip({this.onDragStart, this.onDragUpdate, super.key});

  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: onDragStart,
        onPanUpdate: onDragUpdate,
        child: SizedBox(
          width: 32,
          height: 44,
          child: Center(
            child: AppIcon(
              TablerIcons.grip_vertical,
              size: 14,
              color: EncoreColors.white(0.45),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin vertical rule between toolbar groups.
class ToolbarDivider extends StatelessWidget {
  const ToolbarDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 6),
    color: EncoreColors.white(0.1),
  );
}
