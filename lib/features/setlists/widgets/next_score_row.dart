import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';
import 'order_row.dart';

/// The empty row in the running order while the Scores dropdown is open:
/// the next score goes in there, and it says so. As tall as a piece, it
/// drags like one ([index] is its place in the list), and its buttons jump
/// it to the top or bottom.
class NextScoreRow extends StatelessWidget {
  const NextScoreRow({
    required this.model,
    required this.index,
    this.tight = false,
    this.compact = false,
    super.key,
  });

  final SetlistEditorModel model;
  final int index;

  /// Little room, as in [OrderRow.tight]: no drawn cover.
  final bool tight;

  /// Compact view: one line, as in [OrderRow.compact].
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final radius = compact ? 10.0 : 14.0;
    return ReorderableDragStartListener(
      index: index,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: DashedBox(
          radius: radius,
          color: _outline,
          child: Container(
            height: compact ? OrderRow.compactHeight : OrderRow.height,
            // The fill also takes presses along the whole row.
            decoration: BoxDecoration(
              color: EncoreColors.amber.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(radius),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 36,
                  child: Center(
                    child: AppIcon(
                      TablerIcons.grip_vertical,
                      size: 15,
                      color: EncoreColors.amber,
                    ),
                  ),
                ),
                if (!tight && !compact) ...[
                  // In line with the pieces' covers, past their numbers.
                  const SizedBox(width: 46),
                  DashedBox(
                    radius: 4,
                    color: _outline,
                    child: const SizedBox(
                      width: 43,
                      height: 57,
                      child: Center(
                        child: AppIcon(
                          TablerIcons.plus,
                          size: 16,
                          color: EncoreColors.amber,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(child: _text(context.l10n)),
                if (model.entries.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  SpotButtons(model: model),
                ],
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Color get _outline => EncoreColors.amber.withValues(alpha: 0.6);

  Widget _text(AppLocalizations l10n) {
    final title = Text(
      model.entries.isEmpty ? l10n.setlistFirstHere : l10n.setlistNextHere,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: tight || compact ? TextSize.body : TextSize.subhead,
        weight: FontWeight.w600,
        color: EncoreColors.amber,
      ),
    );
    if (compact) return title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        title,
        Flexible(
          child: Text(
            l10n.setlistNextHint,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

/// The same for a narrow window, where the dropdown covers the order:
/// where the next score goes, in words, with the same two buttons.
class NextScoreBar extends StatelessWidget {
  const NextScoreBar({required this.model, super.key});

  final SetlistEditorModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spot = model.spot;
    final text = model.entries.isEmpty
        ? l10n.setlistNextFirst
        : spot == model.entries.length
        ? l10n.setlistNextBottom
        : spot == 0
        ? l10n.setlistNextTop
        : switch (model.entries[spot - 1]) {
            SetlistEntry(:final score?) => l10n.setlistNextAfter(score.title),
            final slot => l10n.setlistNextAfter(
              slot.note.isEmpty ? l10n.setlistPosition(spot) : slot.note,
            ),
          };
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w500,
              color: EncoreColors.amber,
            ),
          ),
        ),
        if (model.entries.isNotEmpty) ...[
          const SizedBox(width: 8),
          SpotButtons(model: model),
        ],
      ],
    );
  }
}

/// Jumps where scores go in to the top or the bottom of the order. The one
/// for where it already is is dimmed.
class SpotButtons extends StatelessWidget {
  const SpotButtons({required this.model, super.key});

  final SetlistEditorModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final end = model.entries.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        _button(TablerIcons.arrow_bar_to_up, l10n.setlistSpotTop, 0),
        _button(TablerIcons.arrow_bar_to_down, l10n.setlistSpotBottom, end),
      ],
    );
  }

  Widget _button(IconData icon, String tooltip, int to) {
    final there = model.spot == to;
    return SizedBox(
      width: 40,
      height: 36,
      child: Tap(
        onTap: there ? null : () => model.moveSpot(to),
        tooltip: tooltip,
        radius: 11,
        color: there
            ? EncoreColors.disabledFill
            : EncoreColors.amber.withValues(alpha: 0.15),
        child: Center(
          child: AppIcon(
            icon,
            size: 15,
            color: there ? EncoreColors.disabledText : EncoreColors.amber,
          ),
        ),
      ),
    );
  }
}
