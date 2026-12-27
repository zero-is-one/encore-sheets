import 'package:material_ui/material_ui.dart';

import '../../../core/csv_file.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// The column names and first rows of [file] on paper, scrolling sideways
/// when they don't fit.
class CsvPreview extends StatelessWidget {
  const CsvPreview(this.file, {super.key});

  final CsvFile file;

  /// Rows shown.
  static const _count = 4;

  @override
  Widget build(BuildContext context) {
    final rows = file.rows.take(_count).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: EncoreColors.paperWhite,
        child: rows.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  context.l10n.logbookCsvNothing,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.ink,
                  ),
                ),
              )
            : LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: c.maxWidth),
                    child: Table(
                      defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
                      border: TableBorder(
                        horizontalInside: BorderSide(
                          color: EncoreColors.ink.withValues(alpha: 0.12),
                        ),
                      ),
                      children: [
                        TableRow(
                          children: [
                            for (final (i, name) in file.columns.indexed)
                              _cell(
                                name,
                                number: _isNumber(i, rows),
                                header: true,
                              ),
                          ],
                        ),
                        for (final r in rows)
                          TableRow(
                            children: [
                              for (final (i, v) in r.indexed)
                                _cell('$v', number: _isNumber(i, rows)),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  /// Whether column [i] holds numbers. A setlist's minutes may be empty in
  /// every row shown.
  bool _isNumber(int i, List<List<Object>> rows) =>
      rows.any((r) => r[i] is int) ||
      (rows.every((r) => r[i] == '') && i >= rows.first.length - 3);

  Widget _cell(String text, {required bool number, bool header = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        child: Text(
          text,
          maxLines: 1,
          textAlign: number ? TextAlign.end : TextAlign.start,
          style: EncoreText.sans(
            size: TextSize.footnote,
            weight: header ? FontWeight.w600 : FontWeight.w400,
            color: EncoreColors.ink,
          ),
        ),
      );
}
