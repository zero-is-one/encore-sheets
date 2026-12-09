import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/tag_group_dot.dart';

/// A tag in the tag groups editor: its name and how many scores have it,
/// with its group's [color] as a dot and tint. Tapping picks it ([picked]
/// outlines it in amber); dragging carries it to a group, at once with a
/// mouse and after a long press on a touchscreen ([touch]).
class TagChip extends StatelessWidget {
  const TagChip({
    required this.tag,
    required this.count,
    required this.onTap,
    this.color,
    this.picked = false,
    this.touch = false,
    super.key,
  });

  final String tag;
  final int count;
  final VoidCallback onTap;
  final Color? color;
  final bool picked;
  final bool touch;

  Widget _chip({bool lifted = false}) => Container(
    height: 32,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: lifted
          ? EncoreColors.ink
          : color?.withValues(alpha: 0.14) ?? EncoreColors.white(0.07),
      borderRadius: BorderRadius.circular(16),
      border: picked || lifted
          ? Border.all(color: EncoreColors.amber, width: 1.5)
          : null,
      boxShadow: lifted
          ? const [BoxShadow(color: Color(0x66000000), blurRadius: 16)]
          : null,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (color case final c?) TagGroupDot(color: c),
        Text(tag, style: EncoreText.sans(size: 12.5)),
        Text(
          '$count',
          style: EncoreText.sans(size: 11, color: EncoreColors.white(0.45)),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final child = Tap(onTap: onTap, radius: 16, child: _chip());
    final feedback = Material(
      type: MaterialType.transparency,
      child: _chip(lifted: true),
    );
    final ghost = Opacity(opacity: 0.35, child: _chip());
    return touch
        ? LongPressDraggable<String>(
            data: tag,
            feedback: feedback,
            childWhenDragging: ghost,
            child: child,
          )
        : Draggable<String>(
            data: tag,
            feedback: feedback,
            childWhenDragging: ghost,
            child: child,
          );
  }
}
