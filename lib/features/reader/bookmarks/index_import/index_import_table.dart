import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/songbook_index.dart';
import 'index_import_labels.dart';

/// The rows of a songbook index, under a menu for each column that says
/// what it holds. Scrolls both ways, with the menus staying on top; only
/// the rows on screen are built.
class IndexImportTable extends StatefulWidget {
  const IndexImportTable({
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
  State<IndexImportTable> createState() => _IndexImportTableState();
}

class _IndexImportTableState extends State<IndexImportTable> {
  final _across = ScrollController();
  final _down = ScrollController();

  /// Characters in each column's longest cell.
  late final Map<int, int> _longest = {
    for (final c in widget.sheet.columns)
      c: [
        for (var r = 0; r < widget.sheet.rows.length; r++)
          widget.sheet.cell(r, c).length,
      ].reduce(math.max),
  };

  static const _gap = 12.0;

  @override
  void dispose() {
    _across.dispose();
    _down.dispose();
    super.dispose();
  }

  /// Each column's width: by its longest cell, within limits. The widest
  /// takes what's left over in [room].
  Map<int, double> _widths(double room, TextScaler scaler) {
    final scale = scaler.scale(TextSize.callout) / TextSize.callout;
    final widths = {
      for (final MapEntry(key: c, value: n) in _longest.entries)
        c: (n * 7.5 + _gap).clamp(124.0, 280.0) * scale,
    };
    final spare = room - widths.values.fold(0.0, (a, b) => a + b);
    if (spare > 0 && widths.isNotEmpty) {
      final widest = widths.entries
          .reduce((a, b) => b.value > a.value ? b : a)
          .key;
      widths[widest] = widths[widest]! + spare;
    }
    return widths;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final widths = _widths(box.maxWidth, MediaQuery.textScalerOf(context));
        final width = widths.values.fold(0.0, (a, b) => a + b);
        // The scrollbars sit at the edges of the table's box, whatever is
        // scrolled into it.
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: Scrollbar(
            controller: _down,
            thumbVisibility: true,
            notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
            child: Scrollbar(
              controller: _across,
              thumbVisibility: true,
              notificationPredicate: (n) => n.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: _across,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(widths),
                      Divider(height: 1, color: EncoreColors.divider),
                      Expanded(
                        child: ListView.builder(
                          controller: _down,
                          padding: const EdgeInsets.only(bottom: 12),
                          itemCount: widget.rows.length,
                          itemBuilder: (context, i) =>
                              _row(widget.rows[i], widths, box.maxWidth),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(Map<int, double> widths) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, c) in widget.sheet.columns.indexed)
          SizedBox(
            width: widths[c],
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: _gap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  _ColumnMenu(
                    number: i + 1,
                    field: widget.layout.fields[c],
                    onField: (f) => widget.onField(c, f),
                  ),
                  if (widget.layout.headings)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 6),
                      child: Text(
                        widget.sheet.cell(0, c),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: EncoreColors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _row(SheetRow row, Map<int, double> widths, double viewport) {
    final layout = widget.layout;
    // Without the column, every row would say the same: the line under the
    // table says it once.
    final noColumn =
        row.problem == IndexProblem.noTitle &&
            layout.columnOf(IndexField.title) < 0 ||
        row.problem == IndexProblem.noPage && layout.pageColumn < 0;
    final message = noColumn
        ? null
        : row.message(context.l10n, widget.pageCount);
    final bad = row.problem != null && !noColumn;
    final selected = row.index == widget.selected;
    return Tap(
      onTap: () => widget.onSelect(row),
      selected: selected,
      radius: 8,
      color: selected ? EncoreColors.fillActive : Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                children: [
                  for (final c in widget.sheet.columns)
                    SizedBox(
                      width: widths[c],
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 6,
                          end: _gap - 6,
                        ),
                        child: _cell(row, c, bad),
                      ),
                    ),
                ],
              ),
              if (message != null) _message(message, bad, viewport),
            ],
          ),
        ),
      ),
    );
  }

  /// The line under a row's cells. It stays in sight, [viewport] wide,
  /// while the columns scroll across.
  Widget _message(String message, bool bad, double viewport) {
    final color = bad ? EncoreColors.rose : EncoreColors.textSecondary;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: _across,
      builder: (context, child) {
        final across = _across.hasClients ? _across.offset : 0.0;
        return Transform.translate(
          offset: Offset(rtl ? -across : across, 0),
          child: child,
        );
      },
      child: SizedBox(
        width: viewport,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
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
          ),
        ),
      ),
    );
  }

  Widget _cell(SheetRow row, int column, bool bad) {
    final field = widget.layout.fields[column];
    final raw = widget.sheet.cell(row.index, column);
    final onPages = column == widget.layout.pageColumn;
    final wrong = bad && onPages && row.problem != IndexProblem.noTitle;
    Widget text(String t, Color color) => Text(
      t,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(size: TextSize.callout, color: color),
    );
    final moved =
        widget.shift != 0 &&
        (onPages && row.start != null ||
            field == IndexField.end && row.end != null);
    // An end page worked out goes in the End column, or else after the start.
    final filled = row.filledEnd;
    final endColumn = widget.layout.columnOf(IndexField.end);
    if (filled != null && column == endColumn) {
      return text('$filled', EncoreColors.sky);
    }
    final upTo =
        filled != null && endColumn < 0 && onPages && filled > row.start!
        ? '–$filled'
        : '';
    if (!moved && upTo.isNotEmpty) {
      return Text.rich(
        TextSpan(
          text: raw,
          children: [
            TextSpan(
              text: upTo,
              style: const TextStyle(color: EncoreColors.sky),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.callout,
          color: EncoreColors.textPrimary,
        ),
      );
    }
    if (!moved) {
      return text(
        raw,
        wrong
            ? EncoreColors.rose
            : field == IndexField.skip
            ? EncoreColors.textMuted
            : EncoreColors.textPrimary,
      );
    }
    // The sheet's page, then where the shift puts it.
    return Row(
      spacing: 5,
      children: [
        Flexible(child: text(raw, EncoreColors.textMuted)),
        AppIcon(
          TablerIcons.arrow_right,
          size: 11,
          color: EncoreColors.textMuted,
          directional: true,
        ),
        Flexible(
          child: text(
            '${shiftPages(raw, widget.shift)}$upTo',
            wrong ? EncoreColors.rose : EncoreColors.sky,
          ),
        ),
      ],
    );
  }
}

/// A column's heading: what it holds, and a menu to change it.
class _ColumnMenu extends StatelessWidget {
  const _ColumnMenu({
    required this.number,
    required this.field,
    required this.onField,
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
