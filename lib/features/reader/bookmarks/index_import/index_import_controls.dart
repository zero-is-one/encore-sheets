import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// Over the index table: whether its first row is headings, and how far to
/// shift every page. Side by side, or under each other when narrow.
class IndexImportControls extends StatelessWidget {
  const IndexImportControls({
    required this.headings,
    required this.onHeadings,
    required this.shift,
    required this.onShift,
    super.key,
  });

  final bool headings;
  final ValueChanged<bool> onHeadings;
  final int shift;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget label(String text) => Flexible(
      child: Text(text, style: EncoreText.sans(size: TextSize.callout)),
    );
    Widget step(IconData icon, String tooltip, int by) => RoundIconButton(
      icon: icon,
      tooltip: tooltip,
      size: 34,
      iconSize: 14,
      background: EncoreColors.fillRaised,
      onTap: () => onShift(shift + by),
    );
    return Wrap(
      spacing: 32,
      runSpacing: 6,
      children: [
        MergeSemantics(
          // The words flip the switch too.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onHeadings(!headings),
            excludeFromSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                label(l10n.indexImportFirstRowHeadings),
                SizedBox(
                  height: 40,
                  child: Center(
                    widthFactor: 1,
                    child: EncoreSwitch(
                      value: headings,
                      onTap: () => onHeadings(!headings),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            label(l10n.indexImportShift),
            const SizedBox(width: 12),
            step(
              TablerIcons.minus,
              l10n.bookmarkStepEarlier(l10n.indexImportShift),
              -1,
            ),
            SizedBox(
              width: 56,
              height: 40,
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    switch (shift) {
                      > 0 => '+$shift',
                      < 0 => '−${-shift}',
                      _ => '0',
                    },
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: EncoreText.sans(
                      weight: FontWeight.w600,
                      color: shift == 0 ? null : EncoreColors.amber,
                    ),
                  ),
                ),
              ),
            ),
            step(
              TablerIcons.plus,
              l10n.bookmarkStepLater(l10n.indexImportShift),
              1,
            ),
          ],
        ),
      ],
    );
  }
}

/// The PDF page the chosen row starts on, to check the page numbers
/// against. [message] is shown in its place when there's no such page.
class IndexPagePane extends StatelessWidget {
  const IndexPagePane({
    required this.title,
    required this.page,
    required this.message,
    required this.pageView,
    this.fields,
    this.onBack,
    super.key,
  });

  final String title;

  /// 1-based; null when the row has no page in the book.
  final int? page;
  final String? message;

  /// Draws a 1-based page of the PDF.
  final Widget Function(int page) pageView;

  /// In place of the title: fields to correct the row with.
  final Widget? fields;

  /// Back to the table, where the pane takes its place.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final page = this.page;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (onBack case final back?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SoftButton(
              label: l10n.indexImportBackToTable,
              icon: TablerIcons.table,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 12,
              onTap: back,
            ),
          ),
        if (fields case final fields?)
          fields
        else if (title.isNotEmpty)
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(weight: FontWeight.w600),
          ),
        if (page != null)
          Text(
            l10n.findPage(page),
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
        Expanded(
          child: page != null
              ? pageView(page)
              : Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Text(
                    message ?? '',
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.rose,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
