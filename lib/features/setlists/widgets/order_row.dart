import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';

/// One running-order row: number, drag handle, title and composer, length
/// and remove. A placeholder [entry] is drawn dashed and asks to be filled.
class OrderRow extends StatelessWidget {
  const OrderRow({
    required this.entry,
    required this.index,
    required this.selected,
    required this.onTap,
    required this.onRemove,
    super.key,
  });

  final SetlistEntry entry;

  /// Position in the list (for the drag handle), shown 1-based.
  final int index;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final score = entry.score;
    final row = Tap(
      onTap: onTap,
      radius: 14,
      color: selected
          ? EncoreColors.amber.withValues(alpha: 0.12)
          : score == null
          ? Colors.transparent
          : EncoreColors.row,
      border: Border.all(
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.6)
            : score == null
            ? Colors.transparent
            : EncoreColors.divider,
      ),
      child: SizedBox(
        height: 58,
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(
                '${index + 1}',
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: FontWeight.w600,
                  color: selected ? EncoreColors.amber : EncoreColors.textMuted,
                ),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: SizedBox(
                  width: 28,
                  height: 58,
                  child: Center(
                    child: AppIcon(
                      TablerIcons.grip_vertical,
                      size: 14,
                      color: EncoreColors.iconFaint,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: score == null ? _placeholderText(context.l10n) : _text(),
            ),
            if (score != null)
              Text(
                [
                  if (score.keySignature.trim().isNotEmpty)
                    score.keySignature.trim(),
                  context.l10n.setlistRowPages(score.pages),
                ].join(' · '),
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textTertiary,
                ),
              ),
            const SizedBox(width: 4),
            RoundIconButton(
              tooltip: context.l10n.commonRemove,
              key: ValueKey('remove-${entry.key}'),
              size: 40,
              iconSize: 13,
              icon: TablerIcons.x,
              background: Colors.transparent,
              foreground: EncoreColors.textMuted,
              onTap: onRemove,
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
    if (score != null) return row;
    return DashedBox(
      radius: 14,
      color: selected ? Colors.transparent : EncoreColors.iconFaint,
      child: row,
    );
  }

  Widget _text() {
    final score = entry.score!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          score.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w600),
        ),
        Text(
          score.composer,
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

  Widget _placeholderText(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (entry.note.isNotEmpty)
        Text(
          entry.note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w500),
        ),
      Text(
        l10n.setlistPlaceholderRow,
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textMuted,
        ),
      ),
    ],
  );
}

/// Amber insertion line shown where a dragged library score will land.
class DropIndicator extends StatelessWidget {
  const DropIndicator({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 3,
    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}
