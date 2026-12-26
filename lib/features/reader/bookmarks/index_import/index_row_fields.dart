import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../marks/songbook_index.dart';

/// The title and page of row [row] of [sheet], to type over. Keyed by the
/// row, so another row gets fields of its own.
class IndexRowFields extends StatefulWidget {
  const IndexRowFields({
    required this.sheet,
    required this.layout,
    required this.row,
    required this.onCell,
    super.key,
  });

  final SongbookSheet sheet;
  final IndexLayout layout;
  final int row;
  final void Function(int column, String text) onCell;

  @override
  State<IndexRowFields> createState() => _IndexRowFieldsState();
}

class _IndexRowFieldsState extends State<IndexRowFields> {
  /// By column, as either field may be moved to another one.
  final _texts = <int, TextEditingController>{};

  TextEditingController _textOf(int column) => _texts[column] ??=
      TextEditingController(text: widget.sheet.cell(widget.row, column));

  @override
  void dispose() {
    for (final t in _texts.values) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = widget.layout.columnOf(IndexField.title);
    final page = widget.layout.pageColumn;
    return Row(
      spacing: 8,
      children: [
        if (title >= 0)
          Expanded(flex: 5, child: _field(title, l10n.detailsFieldTitle)),
        if (page >= 0)
          Expanded(
            flex: 3,
            child: _field(page, l10n.indexImportPrintedPage, number: true),
          ),
      ],
    );
  }

  Widget _field(int column, String label, {bool number = false}) => TextField(
    key: ValueKey(column),
    controller: _textOf(column),
    onChanged: (t) => widget.onCell(column, t),
    keyboardType: number ? TextInputType.number : null,
    inputFormatters: [
      if (number) FilteringTextInputFormatter.allow(RegExp(r'[\d\s\-–]')),
    ],
    style: EncoreText.sans(size: TextSize.callout),
    cursorColor: EncoreColors.amber,
    decoration: InputDecoration(
      isDense: true,
      labelText: label,
      labelStyle: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textMuted,
      ),
      filled: true,
      fillColor: EncoreColors.fill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
