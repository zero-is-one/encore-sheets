import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../engine/merge_asker.dart';
import '../model/sync_plan.dart';
import 'merge_summary.dart';
import 'sync_texts.dart';

/// The differences in a merge question as a table: one row per field that
/// differs, with this device's value and the other side's side by side.
/// The side that changed first is tagged Older.
class MergeTable extends StatelessWidget {
  const MergeTable({required this.question, required this.other, super.key});

  final MergeQuestion question;

  /// The other side's name.
  final String other;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = mergeRows(l10n, question);
    final older = olderSide(question);
    final value = EncoreText.sans(
      size: TextSize.callout,
      height: 1.4,
      color: EncoreColors.textPrimary,
    );
    final label = EncoreText.sans(
      size: TextSize.callout,
      height: 1.4,
      color: EncoreColors.textTertiary,
    );
    Widget head(SyncSide side) => Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          l10n.sideName(side, other),
          style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w600),
        ),
        if (older == side) _OlderTag(l10n.syncMergeOlder),
      ],
    );
    Widget cell(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      child: child,
    );
    final line = BorderSide(color: EncoreColors.divider);
    return Container(
      decoration: BoxDecoration(
        color: EncoreColors.row,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: SingleChildScrollView(
        child: Table(
          columnWidths: const {
            0: FlexColumnWidth(0.8),
            1: FlexColumnWidth(),
            2: FlexColumnWidth(),
          },
          border: TableBorder(horizontalInside: line),
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          children: [
            TableRow(
              children: [
                const SizedBox.shrink(),
                cell(head(SyncSide.here)),
                cell(head(SyncSide.there)),
              ],
            ),
            for (final r in rows)
              TableRow(
                children: [
                  cell(Text(r.label, style: label)),
                  cell(Text(r.here, style: value)),
                  cell(Text(r.there, style: value)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _OlderTag extends StatelessWidget {
  const _OlderTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.caption,
        weight: FontWeight.w600,
        color: EncoreColors.textSecondary,
      ),
    ),
  );
}
