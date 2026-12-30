import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/own_route.dart';
import '../../../../core/phone.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/unsaved_work.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/songbook_index.dart';
import 'index_import_controls.dart';
import 'index_import_labels.dart';
import 'index_import_list.dart';
import 'index_import_table.dart';
import 'index_row_fields.dart';

/// Shows [sheet] as a table to check and fix before anything is imported,
/// for a PDF of [pageCount] pages drawn by [pageView] (1-based). Returns
/// the pieces to import, or null when cancelled. [editable]: the chosen
/// row's title and page can be typed over, as reading print makes mistakes.
Future<List<IndexRow>?> showIndexImport(
  BuildContext context, {
  required SongbookSheet sheet,
  required int pageCount,
  required Widget Function(int page) pageView,
  bool editable = false,
}) => showDialog<List<IndexRow>>(
  context: context,
  barrierDismissible: false,
  barrierColor: EncoreColors.scrim,
  builder: (context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.all(16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1040, maxHeight: 820),
      child: FrostedPanel(
        padding: const EdgeInsets.all(16),
        child: IndexImportView(
          sheet: sheet,
          pageCount: pageCount,
          pageView: pageView,
          editable: editable,
        ),
      ),
    ),
  ),
);

class IndexImportView extends StatefulWidget {
  const IndexImportView({
    required this.sheet,
    required this.pageCount,
    required this.pageView,
    this.editable = false,
    super.key,
  });

  final SongbookSheet sheet;
  final int pageCount;
  final Widget Function(int page) pageView;
  final bool editable;

  /// At least this wide, the page is shown beside the table; narrower, it
  /// takes the table's place.
  static const wideFrom = 640.0;

  /// Shorter than this, the whole window scrolls. Upright phones need more
  /// with larger text, as their lines wrap.
  static const tallFrom = 460.0;

  @override
  State<IndexImportView> createState() => _IndexImportViewState();
}

class _IndexImportViewState extends State<IndexImportView> {
  late SongbookSheet _sheet = widget.sheet;
  late IndexLayout _layout = _sheet.guess();
  var _shift = 0;

  /// A column was set by hand, so they aren't guessed again.
  var _chosen = false;
  var _onlyProblems = false;

  /// The page is in the table's place (narrow windows).
  var _pageShown = false;

  late List<SheetRow> _rows;

  /// The [SheetRow.index] of the row whose page is shown.
  int? _selected;

  @override
  void initState() {
    super.initState();
    _read();
  }

  void _read() {
    _rows = _sheet.read(_layout, pageCount: widget.pageCount, shift: _shift);
    if (!_rows.any((r) => r.index == _selected)) _selected = null;
    _selected ??=
        (_rows.where((r) => r.entry != null).firstOrNull ?? _rows.firstOrNull)
            ?.index;
    if (!_rows.any((r) => r.problem != null)) _onlyProblems = false;
  }

  /// Something in the table was changed: a link, a file or closing the app
  /// asks first.
  late final Unfinished _changed = Unfinished(() async {
    final l10n = context.l10n;
    final discard = await confirmDestructive(
      context,
      title: l10n.browseDiscardEditsTitle,
      body: l10n.indexImportDiscardBody,
      action: l10n.browseDiscardEdits,
      cancel: l10n.browseKeepEditing,
    );
    if (discard && mounted) {
      UnsavedWork.setUnfinished(_changed, on: false);
      closeOwnRoute(context);
    }
    return discard || !mounted;
  });

  @override
  void dispose() {
    UnsavedWork.setUnfinished(_changed, on: false);
    super.dispose();
  }

  void _change(VoidCallback change) {
    UnsavedWork.setUnfinished(_changed, on: true);
    setState(change);
  }

  void _setField(int column, IndexField field) => _change(() {
    _chosen = true;
    _layout = _layout.withField(column, field);
    _read();
  });

  void _setHeadings(bool on) => _change(() {
    _layout = _chosen ? _layout.withHeadings(on) : _sheet.guess(headings: on);
    _read();
  });

  void _setCell(int row, int column, String text) => _change(() {
    _sheet = _sheet.withCell(row, column, text);
    _read();
  });

  void _setShift(int shift) => _change(() {
    _shift = shift;
    _read();
  });

  void _select(SheetRow row) => setState(() {
    _selected = row.index;
    _pageShown = true;
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= IndexImportView.wideFrom;
      final phone = PhoneScreen.upright(context);
      final scale = phone
          ? MediaQuery.textScalerOf(context).scale(TextSize.callout) /
                TextSize.callout
          : 1.0;
      final tall =
          box.maxHeight >= IndexImportView.tallFrom * math.max(1, scale);
      // Rows over the whole window would leave nothing to scroll it by:
      // on a phone, some of the window always shows beside them.
      final rowsHeight = PhoneScreen.either(context) && !wide && !_pageShown
          ? (box.maxHeight - 64).clamp(140.0, phone ? 340.0 : 260.0)
          : 260.0;
      // The same widgets either way: the keyboard coming up for a field
      // makes it short, and mustn't take the field away.
      return SingleChildScrollView(
        primary: false,
        physics: tall ? const NeverScrollableScrollPhysics() : null,
        child: SizedBox(
          height: tall ? box.maxHeight : null,
          child: _content(
            context,
            wide,
            phone,
            (child) => Expanded(
              flex: tall ? 1 : 0,
              child: SizedBox(height: tall ? null : rowsHeight, child: child),
            ),
          ),
        ),
      );
    },
  );

  /// [sized] gives the table its height. On an upright phone ([phone]) the
  /// table is a list, with the hint in it.
  Widget _content(
    BuildContext context,
    bool wide,
    bool phone,
    Widget Function(Widget child) sized,
  ) {
    final l10n = context.l10n;
    final entries = [for (final r in _rows) ?r.entry];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(
          l10n.indexImportTitle,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        if (!phone)
          Text(
            l10n.indexImportHint,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        IndexImportControls(
          headings: _layout.headings,
          onHeadings: _setHeadings,
          shift: _shift,
          onShift: _setShift,
        ),
        sized(_body(wide, phone)),
        ..._summary(l10n),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            SoftButton(
              label: l10n.commonCancel,
              height: 44,
              radius: 12,
              onTap: () => Navigator.of(context).pop(),
            ),
            Flexible(
              child: AmberButton(
                label: l10n.indexImportImport(entries.length),
                height: 44,
                radius: 12,
                onTap: entries.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(entries),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _body(bool wide, bool phone) {
    final rows = _onlyProblems
        ? [
            for (final r in _rows)
              if (r.problem != null) r,
          ]
        : _rows;
    final table = phone
        ? IndexImportList(
            sheet: _sheet,
            layout: _layout,
            rows: rows,
            shift: _shift,
            pageCount: widget.pageCount,
            selected: _selected,
            onField: _setField,
            onSelect: _select,
          )
        : IndexImportTable(
            sheet: _sheet,
            layout: _layout,
            rows: rows,
            shift: _shift,
            pageCount: widget.pageCount,
            selected: _selected,
            onField: _setField,
            onSelect: _select,
          );
    final row = _rows.where((r) => r.index == _selected).firstOrNull;
    if (row == null) return table;
    final start = row.start;
    final pane = IndexPagePane(
      title: row.title,
      page: start != null && start >= 1 && start <= widget.pageCount
          ? start
          : null,
      message: row.message(context.l10n, widget.pageCount),
      pageView: widget.pageView,
      fields: widget.editable
          ? IndexRowFields(
              key: ValueKey(row.index),
              sheet: _sheet,
              layout: _layout,
              row: row.index,
              onCell: (column, text) => _setCell(row.index, column, text),
            )
          : null,
      onBack: wide ? null : () => setState(() => _pageShown = false),
    );
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Expanded(flex: 5, child: table),
          Expanded(flex: 3, child: pane),
        ],
      );
    }
    // The table is kept, so it's still scrolled to the same row.
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: _pageShown,
          child: ExcludeFocus(excluding: _pageShown, child: table),
        ),
        if (_pageShown) pane,
      ],
    );
  }

  /// Under the table: what's left out, and what has no end page.
  List<Widget> _summary(AppLocalizations l10n) {
    Widget line(String text, Color color) => Text(
      text,
      style: EncoreText.sans(size: TextSize.callout, color: color),
    );
    final noTitles = _layout.columnOf(IndexField.title) < 0;
    final noPages = _layout.pageColumn < 0;
    if (noTitles || noPages) {
      return [
        if (noTitles) line(l10n.indexImportChooseTitle, EncoreColors.attention),
        if (noPages) line(l10n.indexImportChoosePage, EncoreColors.attention),
      ];
    }
    final problems = _rows.where((r) => r.problem != null).length;
    final noEnd = _rows.where((r) => r.filledEnd != null).length;
    return [
      if (problems > 0)
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            line(l10n.indexImportProblems(problems), EncoreColors.rose),
            SoftButton(
              label: _onlyProblems
                  ? l10n.indexImportShowAll
                  : l10n.indexImportShowProblems,
              icon: _onlyProblems ? TablerIcons.list : TablerIcons.filter,
              height: 34,
              radius: 10,
              fontSize: 13,
              horizontal: 12,
              onTap: () => setState(() {
                _onlyProblems = !_onlyProblems;
                _pageShown = false;
              }),
            ),
          ],
        ),
      if (noEnd > 0)
        line(l10n.indexImportNoEnd(noEnd), EncoreColors.textTertiary),
    ];
  }
}
