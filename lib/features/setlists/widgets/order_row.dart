import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';
import '../setlist_editor_model.dart';

/// One running-order row: the grip that drags it, number, cover, title and
/// composer, and remove. An [entry] with no score (one that hasn't
/// synced here yet) is drawn dashed; it can be moved and removed.
class OrderRow extends StatelessWidget {
  const OrderRow({
    required this.entry,
    required this.index,
    required this.dragIndex,
    required this.selected,
    required this.onTap,
    required this.onRemove,
    this.compact = false,
    super.key,
  });

  static const height = 74.0;

  final SetlistEntry entry;

  /// Position in the order, shown 1-based.
  final int index;

  /// Position in the list on screen, for the grip: it counts the "Adding
  /// here" line too.
  final int dragIndex;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  /// Little room (the Scores dropdown is beside it): a smaller number and
  /// cover, and Remove only on the selected row.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final score = entry.score;
    final row = Tap(
      onTap: onTap,
      selected: selected,
      radius: 14,
      color: selected
          ? EncoreColors.fillActive
          : score == null
          ? Colors.transparent
          : EncoreColors.row,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            OrderGrip(index: dragIndex),
            SizedBox(
              width: compact ? 32 : 46,
              child: Text(
                '${index + 1}',
                textAlign: TextAlign.center,
                maxLines: 1,
                style: EncoreText.serif(
                  size: compact ? TextSize.title : TextSize.headline,
                  color: selected ? EncoreColors.amber : EncoreColors.textMuted,
                ),
              ),
            ),
            SizedBox(
              width: compact ? 36 : 43,
              child: score == null
                  ? Center(
                      child: AppIcon(
                        TablerIcons.cloud_download,
                        size: 16,
                        color: EncoreColors.textMuted,
                      ),
                    )
                  : ScoreCover(score: score),
            ),
            const SizedBox(width: 12),
            Expanded(child: _text(context.l10n)),
            if (!compact || selected)
              RoundIconButton(
                tooltip: context.l10n.commonRemove,
                key: ValueKey('remove-${entry.key}'),
                size: 40,
                iconSize: 14,
                icon: TablerIcons.x,
                background: Colors.transparent,
                foreground: EncoreColors.textSecondary,
                onTap: onRemove,
              ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
    if (score != null) return row;
    return DashedBox(radius: 14, color: EncoreColors.iconFaint, child: row);
  }

  Widget _text(AppLocalizations l10n) {
    final score = entry.score;
    final missing = score == null;
    final title = missing ? entry.note : score.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (title.isNotEmpty)
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: compact ? TextSize.body : TextSize.subhead,
              weight: FontWeight.w600,
              color: missing ? EncoreColors.textMuted : null,
            ),
          ),
        Text(
          missing ? l10n.setlistMissingScore : score.composer,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
      ],
    );
  }
}

/// The dots that drag row [index] of the list.
class OrderGrip extends StatelessWidget {
  const OrderGrip({required this.index, super.key});

  final int index;

  @override
  Widget build(BuildContext context) => ReorderableDragStartListener(
    index: index,
    child: Semantics(
      label: context.l10n.setlistDragToReorder,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: ColoredBox(
          // Takes presses between the dots too.
          color: Colors.transparent,
          child: SizedBox(
            width: 36,
            height: OrderRow.height,
            child: Center(
              child: AppIcon(
                TablerIcons.grip_vertical,
                size: 15,
                color: EncoreColors.iconFaint,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
