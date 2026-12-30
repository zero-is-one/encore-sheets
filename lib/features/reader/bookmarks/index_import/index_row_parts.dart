import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/songbook_index.dart';
import 'index_import_labels.dart';

/// What the index table and the phone's list say about a row.
extension SheetRowInLayout on SheetRow {
  /// Its problem is one every row has, as no column holds the titles or
  /// pages: the line under the rows says it once.
  bool _noColumn(IndexLayout layout) =>
      problem == IndexProblem.noTitle &&
          layout.columnOf(IndexField.title) < 0 ||
      problem == IndexProblem.noPage && layout.pageColumn < 0;

  bool isBad(IndexLayout layout) => problem != null && !_noColumn(layout);

  /// The line under the row, if any.
  String? said(AppLocalizations l10n, IndexLayout layout, int pageCount) =>
      _noColumn(layout) ? null : message(l10n, pageCount);
}

/// The line under a row: why it can't be imported, in red ([bad]), or
/// something worth knowing.
class IndexRowMessage extends StatelessWidget {
  const IndexRowMessage(this.message, {required this.bad, super.key});

  final String message;
  final bool bad;

  @override
  Widget build(BuildContext context) {
    final color = bad ? EncoreColors.rose : EncoreColors.textSecondary;
    return Row(
      spacing: 6,
      children: [
        AppIcon(
          bad ? TablerIcons.alert_circle : TablerIcons.info_circle,
          size: 13,
          color: color,
        ),
        Expanded(
          child: Text(
            message,
            style: EncoreText.sans(size: TextSize.footnote, color: color),
          ),
        ),
      ],
    );
  }
}

/// A column's heading: what it holds, and a menu to change it.
class IndexColumnMenu extends StatelessWidget {
  const IndexColumnMenu({
    required this.number,
    required this.field,
    required this.onField,
    super.key,
  });

  final int number;
  final IndexField field;
  final ValueChanged<IndexField> onField;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final used = field != IndexField.skip;
    final color = used ? EncoreColors.amber : EncoreColors.textTertiary;
    return PopupMenuButton<IndexField>(
      tooltip: l10n.indexImportColumn(number, field.label(l10n)),
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      onSelected: onField,
      itemBuilder: (_) => [
        for (final f in IndexField.values)
          PopupMenuItem(
            value: f,
            height: 44,
            child: Row(
              spacing: 10,
              children: [
                SizedBox(
                  width: 14,
                  child: f == field
                      ? const AppIcon(
                          TablerIcons.check,
                          color: EncoreColors.amber,
                        )
                      : null,
                ),
                Text(
                  f.label(l10n),
                  style: EncoreText.sans(size: TextSize.callout),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: used
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : EncoreColors.fillRaised,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Flexible(
              child: Text(
                field.label(l10n),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
            AppIcon(TablerIcons.chevron_down, size: 12, color: color),
          ],
        ),
      ),
    );
  }
}
