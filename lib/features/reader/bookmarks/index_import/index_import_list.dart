import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/songbook_index.dart';
import 'index_row_parts.dart';

/// [IndexImportTable] for an upright phone: a list, so nothing scrolls
/// sideways. Each row has its title and pages on one line and what the
/// other columns hold under it. The columns' menus stay on top; many of
/// them scroll there.
class IndexImportList extends StatefulWidget {
  const IndexImportList({
    required this.sheet,
    required this.layout,
    required this.rows,
    required this.shift,
    required this.pageCount,
    required this.selected,
    required this.onField,
    required this.onSelect,
    super.key,
  });

  final SongbookSheet sheet;
  final IndexLayout layout;

  /// The rows to show, as read with [layout] and [shift].
  final List<SheetRow> rows;
  final int shift;
  final int pageCount;

  /// The [SheetRow.index] of the row whose page is shown.
  final int? selected;
  final void Function(int column, IndexField field) onField;
  final ValueChanged<SheetRow> onSelect;

  @override
  State<IndexImportList> createState() => _IndexImportListState();
}

class _IndexImportListState extends State<IndexImportList> {
  final _menus = ScrollController();
  final _down = ScrollController();

  /// The menus' most height: two lines of them, and a bit of the next.
  static const _menusHeight = 148.0;

  @override
  void dispose() {
    _menus.dispose();
    _down.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.min(_menusHeight, box.maxHeight / 2),
            ),
            child: Scrollbar(
              controller: _menus,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _menus,
                padding: const EdgeInsets.only(bottom: 8),
                child: _columnMenus(box.maxWidth),
              ),
            ),
          ),
          Divider(height: 1, color: EncoreColors.divider),
          Expanded(
            child: Scrollbar(
              controller: _down,
              thumbVisibility: true,
              child: ListView.builder(
                controller: _down,
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: widget.rows.length + 1,
                itemBuilder: (context, i) =>
                    i == 0 ? _hint(context.l10n) : _row(widget.rows[i - 1]),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _hint(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
    child: Text(
      l10n.indexImportHint,
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textTertiary,
      ),
    ),
  );

  /// Each menu, over the column's heading (or first cell): a list doesn't
  /// show which column is which.
  Widget _columnMenus(double room) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (i, c) in widget.sheet.columns.indexed)
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.min(160, room)),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                IndexColumnMenu(
                  number: i + 1,
                  field: widget.layout.fields[c],
                  onField: (f) => widget.onField(c, f),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    widget.sheet.cell(0, c),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _row(SheetRow row) {
    final l10n = context.l10n;
    final layout = widget.layout;
    final bad = row.isBad(layout);
    final message = row.said(l10n, layout, widget.pageCount);
    final selected = row.index == widget.selected;
    final onOwnLine = {
      layout.columnOf(IndexField.title),
      layout.pageColumn,
      layout.columnOf(IndexField.end),
    };
    final others = [
      for (final c in widget.sheet.columns)
        if (!onOwnLine.contains(c))
          if (widget.sheet.cell(row.index, c) case final cell
              when cell.isNotEmpty)
            cell,
    ].join(' · ');
    return Tap(
      onTap: () => widget.onSelect(row),
      selected: selected,
      radius: 8,
      color: selected ? EncoreColors.fillActive : Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              LayoutBuilder(
                builder: (context, box) => Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: Text(
                        row.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(weight: FontWeight.w600),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
                      child: _pages(l10n, row, bad),
                    ),
                  ],
                ),
              ),
              if (others.isNotEmpty)
                Text(
                  others,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              if (message != null) IndexRowMessage(message, bad: bad),
            ],
          ),
        ),
      ),
    );
  }

  /// The row's pages, start and end in one; after a shift, the sheet's
  /// pages before them. A blue end was worked out.
  Widget _pages(AppLocalizations l10n, SheetRow row, bool bad) {
    final style = EncoreText.sans(size: TextSize.callout);
    Widget line(InlineSpan span) => Text.rich(
      span,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final layout = widget.layout;
    final printed = [
      widget.sheet.cell(row.index, layout.pageColumn),
      widget.sheet.cell(row.index, layout.columnOf(IndexField.end)),
    ].where((t) => t.isNotEmpty).toSet().join('–');
    final wrong = bad && row.problem != IndexProblem.noTitle;
    final start = row.start;
    if (start == null) {
      return line(
        TextSpan(
          text: printed,
          style: TextStyle(color: wrong ? EncoreColors.rose : null),
        ),
      );
    }
    final shifted = widget.shift != 0;
    final filled = row.filledEnd;
    final end = filled ?? row.end ?? start;
    final label = end == start
        ? l10n.bookmarkPage(start)
        : l10n.bookmarkPageRange(start, end);
    final color = wrong
        ? EncoreColors.rose
        : shifted
        ? EncoreColors.sky
        : EncoreColors.textPrimary;
    // Where the worked out end is in the label.
    final at = filled == null || end == start
        ? label.length
        : label.lastIndexOf('$end');
    final pages = line(
      TextSpan(
        style: TextStyle(color: color),
        children: [
          TextSpan(text: label.substring(0, at)),
          TextSpan(
            text: label.substring(at),
            style: const TextStyle(color: EncoreColors.sky),
          ),
        ],
      ),
    );
    if (!shifted) return pages;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Flexible(
          child: line(
            TextSpan(
              text: printed,
              style: TextStyle(color: EncoreColors.textMuted),
            ),
          ),
        ),
        AppIcon(
          TablerIcons.arrow_right,
          size: 11,
          color: EncoreColors.textMuted,
          directional: true,
        ),
        Flexible(child: pages),
      ],
    );
  }
}
