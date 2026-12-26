import 'songbook_index_guess.dart';

/// A piece from a songbook index: its title, 0-based pages and details.
typedef IndexRow = ({
  String title,
  int start,
  int end,
  String composer,
  String genre,
  String key,
  List<String> tags,
});

/// What a column of a songbook index holds.
enum IndexField {
  title,

  /// The first page. A cell that holds a range counts from its first page.
  start,
  end,

  /// The first page, or a range ("12-15").
  pages,
  composer,
  genre,
  key,

  /// Tags, split at "|".
  tags,
  skip,
}

/// How to read a songbook index: what each column holds, and whether the
/// first row is headings. Every field but [IndexField.skip] is held by one
/// column at most, and only one of start and pages is used.
class IndexLayout {
  const IndexLayout({required this.headings, required this.fields});

  final bool headings;

  /// One per column of the sheet.
  final List<IndexField> fields;

  int columnOf(IndexField f) => fields.indexOf(f);

  /// The column with the first page in it, or -1.
  int get pageColumn => fields.indexWhere(_isPage);

  static bool _isPage(IndexField f) =>
      f == IndexField.start || f == IndexField.pages;

  /// This layout with [column] holding [field]. The column that held it
  /// before is skipped.
  IndexLayout withField(int column, IndexField field) {
    bool taken(IndexField f) =>
        f == field && f != IndexField.skip || _isPage(f) && _isPage(field);
    return IndexLayout(
      headings: headings,
      fields: [
        for (final (i, f) in fields.indexed)
          i == column
              ? field
              : taken(f)
              ? IndexField.skip
              : f,
      ],
    );
  }

  IndexLayout withHeadings(bool on) =>
      IndexLayout(headings: on, fields: fields);
}

/// Why a row can't be imported.
enum IndexProblem { noTitle, noPage, beforeFirst, pastLast }

/// Something about a row's end page worth knowing; it's still imported.
enum IndexNote {
  /// The end is past the last page, so the piece stops there.
  endPastLast,

  /// The end comes before the start, so the piece is one page.
  endBeforeStart,
}

/// One row of the sheet, read with a layout and a page shift.
class SheetRow {
  const SheetRow({
    required this.index,
    required this.title,
    this.start,
    this.end,
    this.filledEnd,
    this.problem,
    this.note,
    this.entry,
  });

  /// Where it is in [SongbookSheet.rows].
  final int index;
  final String title;

  /// Its pages after the shift, from 1, as the sheet has them: they may be
  /// outside the book. [end] is null when the sheet gives none.
  final int? start;
  final int? end;

  /// The end page worked out for a piece the sheet gives none: the page
  /// before the next piece, from 1.
  final int? filledEnd;

  final IndexProblem? problem;
  final IndexNote? note;

  /// The piece it makes; null when there's a [problem].
  final IndexRow? entry;

  /// This row with its piece ending on page [last], from 1.
  SheetRow _filledTo(int last) {
    final e = entry!;
    return SheetRow(
      index: index,
      title: title,
      start: start,
      filledEnd: last,
      entry: (
        title: e.title,
        start: e.start,
        end: last - 1,
        composer: e.composer,
        genre: e.genre,
        key: e.key,
        tags: e.tags,
      ),
    );
  }
}

/// A songbook index as a table of cells: CSV, semicolon-separated or
/// tab-separated text, one piece a line.
class SongbookSheet {
  SongbookSheet._(this.rows, this.width);

  factory SongbookSheet.parse(String text) {
    final lines = [
      for (final l in text.split(RegExp(r'\r\n?|\n')))
        if (l.trim().isNotEmpty) l,
    ];
    if (lines.isEmpty) return SongbookSheet._(const [], 0);
    final sep = _separator(_wholeRows(lines, '\t;,').first);
    final rows = [for (final l in _wholeRows(lines, sep)) _cells(l, sep)];
    final width = rows.fold(0, (w, r) => r.length > w ? r.length : w);
    return SongbookSheet._(rows, width);
  }

  /// The sheet with these [rows] of cells.
  factory SongbookSheet.of(List<List<String>> rows) => SongbookSheet._(
    rows,
    rows.fold(0, (w, r) => r.length > w ? r.length : w),
  );

  /// This sheet with [text] in one cell.
  SongbookSheet withCell(int row, int column, String text) => SongbookSheet.of([
    for (final (i, r) in rows.indexed)
      i == row
          ? [
              for (var c = 0; c < width; c++)
                c == column
                    ? text
                    : c < r.length
                    ? r[c]
                    : '',
            ]
          : r,
  ]);

  /// Every row of the file, headings included. Rows may be shorter than
  /// [width].
  final List<List<String>> rows;

  /// Columns in the widest row.
  final int width;

  /// The columns with anything in them.
  late final List<int> columns = [
    for (var c = 0; c < width; c++)
      if (rows.any((r) => c < r.length && r[c].trim().isNotEmpty)) c,
  ];

  /// The trimmed cell, empty past the end of a short row.
  String cell(int row, int column) =>
      column >= 0 && column < rows[row].length ? rows[row][column].trim() : '';

  /// The best guess at what the columns hold. [headings] says whether the
  /// first row is headings; null guesses that too.
  IndexLayout guess({bool? headings}) =>
      guessIndexLayout(this, headings: headings);

  /// The rows as [layout] reads them, every page moved by [shift], for a
  /// book of [pageCount] pages. Pages are counted from 1 in the sheet. A
  /// piece without an end page runs to the page before the next piece, the
  /// last one to the end of the book; pieces starting on the same page as
  /// the next one are that page only.
  List<SheetRow> read(
    IndexLayout layout, {
    required int pageCount,
    int shift = 0,
  }) {
    final out = [
      for (var i = layout.headings ? 1 : 0; i < rows.length; i++)
        _read(i, layout, pageCount, shift),
    ];
    // Every row that starts in the book, by page, then in the sheet's order
    // (sort isn't stable). One without a title still ends the piece before.
    final byPage = [
      for (final (i, r) in out.indexed)
        if (r.start case final s? when s >= 1 && s <= pageCount)
          (i: i, page: s),
    ]..sort((a, b) => a.page != b.page ? a.page - b.page : a.i - b.i);
    for (final (n, at) in byPage.indexed) {
      final row = out[at.i];
      if (row.entry == null || row.end != null) continue;
      final last = n + 1 < byPage.length ? byPage[n + 1].page - 1 : pageCount;
      out[at.i] = row._filledTo(last < at.page ? at.page : last);
    }
    return out;
  }

  SheetRow _read(int i, IndexLayout layout, int pageCount, int shift) {
    String at(IndexField f) => cell(i, layout.columnOf(f));
    final title = at(IndexField.title);
    final pageColumn = layout.pageColumn;
    final found = _pages.firstMatch(cell(i, pageColumn));
    final first = int.tryParse(found?[1] ?? '');
    final range =
        pageColumn >= 0 && layout.fields[pageColumn] == IndexField.pages
        ? int.tryParse(found?[2] ?? '')
        : null;
    final last =
        range ?? int.tryParse(_number.firstMatch(at(IndexField.end))?[0] ?? '');
    final start = first == null ? null : first + shift;
    // 0 in the end column is a blank.
    final end = last == null || last == 0 ? null : last + shift;

    final problem = title.isEmpty
        ? IndexProblem.noTitle
        : start == null
        ? IndexProblem.noPage
        : start < 1
        ? IndexProblem.beforeFirst
        : start > pageCount
        ? IndexProblem.pastLast
        : null;
    if (problem != null || start == null) {
      return SheetRow(
        index: i,
        title: title,
        start: start,
        end: end,
        problem: problem,
      );
    }
    return SheetRow(
      index: i,
      title: title,
      start: start,
      end: end,
      note: end == null
          ? null
          : end < start
          ? IndexNote.endBeforeStart
          : end > pageCount
          ? IndexNote.endPastLast
          : null,
      entry: (
        title: title,
        start: start - 1,
        end: (end ?? start).clamp(start, pageCount) - 1,
        composer: at(IndexField.composer),
        genre: at(IndexField.genre),
        key: at(IndexField.key),
        tags: [
          for (final t in at(IndexField.tags).split('|'))
            if (t.trim().isNotEmpty) t.trim(),
        ],
      ),
    );
  }
}

/// [cell], a page or a range, with its pages moved by [by].
String shiftPages(String cell, int by) => cell.replaceFirstMapped(
  _pages,
  (m) => [
    for (final n in [m[1], m[2]])
      if (int.tryParse(n ?? '') case final page?) '${page + by}',
  ].join('–'),
);

final _pages = RegExp(r'(\d+)\s*(?:[-–]\s*(\d+))?');
final _number = RegExp(r'\d+');

/// The separator [line] uses most: tab, semicolon or comma.
String _separator(String line) {
  final counts = {
    for (final s in ['\t', ';', ',']) s: s.allMatches(line).length,
  };
  final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
  return best.value == 0 ? ',' : best.key;
}

/// [lines] with those a line break inside a "double-quoted" cell cut in two
/// put together again, the break as a space. [seps]: what can separate the
/// cells. A quote that never closes, or closes in the middle of a cell, is
/// a stray one: its line stands alone.
List<String> _wholeRows(List<String> lines, String seps) {
  final rows = <String>[];
  for (var i = 0; i < lines.length; i++) {
    var last = i;
    var open = _endsQuoted(lines[i], seps) ?? false;
    while (open && ++last < lines.length) {
      final more = _endsQuoted(lines[last], seps, quoted: true);
      if (more == null) break;
      open = more;
    }
    if (open) last = i;
    rows.add(lines.sublist(i, last + 1).join(' '));
    i = last;
  }
  return rows;
}

/// Whether [line] ends inside a quoted cell, [quoted] if it starts in one.
/// Null when a quote closes with more of its cell after it.
bool? _endsQuoted(String line, String seps, {bool quoted = false}) {
  var start = !quoted;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (!quoted) {
      quoted = start && c == '"';
      start = seps.contains(c);
    } else if (c == '"') {
      if (i + 1 < line.length && line[i + 1] == '"') {
        i++;
      } else if (i + 1 < line.length && !seps.contains(line[i + 1])) {
        return null;
      } else {
        quoted = false;
      }
    }
  }
  return quoted;
}

/// The cells of one [line] split at [sep], with "double-quoted" cells
/// holding separators and "" for a quote.
List<String> _cells(String line, String sep) {
  final cells = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quoted) {
      if (c == '"' && i + 1 < line.length && line[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        cell.write(c);
      }
    } else if (c == '"' && cell.isEmpty) {
      quoted = true;
    } else if (c == sep) {
      cells.add(cell.toString());
      cell.clear();
    } else {
      cell.write(c);
    }
  }
  return cells..add(cell.toString());
}
