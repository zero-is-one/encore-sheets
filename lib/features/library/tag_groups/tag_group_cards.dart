import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/tag_group.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/theme/tag_group_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/tag_group_dot.dart';

/// What a group's ⋯ menu does.
enum TagGroupAction { edit, delete }

/// A place tags can be dropped: highlighted while a tag hovers over it.
/// [onDrop] gets the tag; [onTap] is for a tag picked by tapping.
class TagDropZone extends StatelessWidget {
  const TagDropZone({
    required this.onDrop,
    required this.builder,
    this.onTap,
    super.key,
  });

  final ValueChanged<String> onDrop;
  final VoidCallback? onTap;
  final Widget Function(bool hovering) builder;

  @override
  Widget build(BuildContext context) => DragTarget<String>(
    onAcceptWithDetails: (d) => onDrop(d.data),
    builder: (context, candidates, _) {
      final child = builder(candidates.isNotEmpty);
      return onTap == null
          ? child
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: child,
            );
    },
  );
}

/// One tag group as a card: its color, name, how many tags, a ⋯ menu
/// ([onAction]) and its [tags] (chips). Tags dropped on it, or tapped in
/// while one is picked, join it.
class TagGroupCard extends StatelessWidget {
  const TagGroupCard({
    required this.group,
    required this.tags,
    required this.emptyText,
    required this.onDrop,
    required this.onAction,
    this.onTap,
    super.key,
  });

  final TagGroup group;
  final List<Widget> tags;

  /// Shown when the group has no tags yet ("Drag tags here").
  final String emptyText;
  final ValueChanged<String> onDrop;
  final ValueChanged<TagGroupAction> onAction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = tagGroupColor(group.color);
    return TagDropZone(
      onDrop: onDrop,
      onTap: onTap,
      builder: (hovering) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
        decoration: BoxDecoration(
          color: hovering
              ? EncoreColors.amber.withValues(alpha: 0.12)
              : EncoreColors.white(0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hovering || onTap != null
                ? EncoreColors.amber.withValues(alpha: 0.5)
                : EncoreColors.white(0.07),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 8,
              children: [
                TagGroupDot(color: color, size: 11),
                Expanded(
                  child: Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.serif(size: 16),
                  ),
                ),
                Text(
                  l10n.tagGroupsTagCount(tags.length),
                  style: EncoreText.sans(
                    size: 11.5,
                    color: EncoreColors.white(0.45),
                  ),
                ),
                PopupMenuButton<TagGroupAction>(
                  tooltip: l10n.tagGroupsOptions,
                  color: EncoreColors.ink,
                  onSelected: onAction,
                  icon: AppIcon(
                    TablerIcons.dots,
                    size: 15,
                    color: EncoreColors.white(0.6),
                  ),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: TagGroupAction.edit,
                      child: _MenuRow(
                        icon: TablerIcons.pencil,
                        label: l10n.commonEdit,
                      ),
                    ),
                    PopupMenuItem(
                      value: TagGroupAction.delete,
                      child: _MenuRow(
                        icon: TablerIcons.trash,
                        label: l10n.tagGroupsDelete,
                        color: EncoreColors.rose,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: tags.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        emptyText,
                        style: EncoreText.sans(
                          size: 12.5,
                          color: EncoreColors.white(0.4),
                        ),
                      ),
                    )
                  : Wrap(spacing: 6, runSpacing: 6, children: tags),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      AppIcon(icon, size: 14, color: color ?? Colors.white),
      Text(label, style: EncoreText.sans(size: 13, color: color)),
    ],
  );
}

/// The dashed "New group" card. A tag dropped on it starts a group with
/// that tag.
class NewTagGroupCard extends StatelessWidget {
  const NewTagGroupCard({required this.onTap, required this.onDrop, super.key});

  final VoidCallback onTap;
  final ValueChanged<String> onDrop;

  @override
  Widget build(BuildContext context) => TagDropZone(
    onDrop: onDrop,
    builder: (hovering) => Tap(
      onTap: onTap,
      radius: 16,
      color: hovering
          ? EncoreColors.amber.withValues(alpha: 0.12)
          : Colors.transparent,
      child: DashedBox(
        color: EncoreColors.amber.withValues(alpha: 0.5),
        child: SizedBox(
          height: 96,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                const AppIcon(
                  TablerIcons.plus,
                  size: 16,
                  color: EncoreColors.amber,
                ),
                Text(
                  context.l10n.tagGroupsNew,
                  style: EncoreText.sans(size: 14, color: EncoreColors.amber),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
