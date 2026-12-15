import 'songbook_index.dart';

/// Headings we know, as [_plain] leaves them. The first list of a pair is
/// looked for before the second, whatever the order of the columns.
const _titles = [
  ['title', 'name', 'song'],
  ['songtitle', 'piecetitle', 'songname', 'piece', 'tune', 'work'],
];
const _starts = [
  ['pages', 'page', 'start'],
  [
    'startpage', 'firstpage', 'startingpage', 'beginpage', 'frompage', //
    'pagestart', 'pageno', 'pagenumber', 'pagenumbers', 'pagenum', 'pagerange',
    'pdfpage', 'first', 'from', 'begin', 'pg', 'pgs', 'p', 'pp',
  ],
];
const _ends = [
  ['end'],
  ['endpage', 'lastpage', 'endingpage', 'topage', 'pageend', 'last', 'to'],
];
const _details = {
  IndexField.composer: ['composer', 'composers', 'artist', 'artists'],
  IndexField.genre: ['genre', 'genres'],
  IndexField.key: ['key', 'keys'],
  IndexField.tags: ['tags', 'tag'],
};

/// A heading in lower case without spaces and punctuation: "Start Page",
/// "start_page" and "Start-page" are one heading, as are "Page no." and
/// "Page No".
String _plain(String heading) =>
    heading.toLowerCase().replaceAll(RegExp(r'[\s_.:#\-]+'), '');

/// A cell that is a page or a range and nothing else, give or take a "p.".
final _pageCell = RegExp(
  r'^(?:p|pp|pg|page|pages)?\.?\s*\d+\s*(?:[-–]\s*\d+)?$',
  caseSensitive: false,
);
final _wholeNumber = RegExp(r'^\d+$');
final _range = RegExp(r'\d\s*[-–]\s*\d');
final _digit = RegExp(r'\d');

/// The best guess at what [sheet]'s columns hold: by their headings, then
/// by what's in them. With neither to go on, the columns are title, pages,
/// composer. [headings] says whether the first row is headings; null
/// guesses that too.
IndexLayout guessIndexLayout(SongbookSheet sheet, {bool? headings}) {
  if (sheet.rows.isEmpty) return const IndexLayout(headings: false, fields: []);
  return _Guess(sheet, headings).layout();
}

class _Guess {
  _Guess(this.sheet, bool? headings) {
    final found = headings == false ? false : _findNamed(sure: headings);
    if (found) {
      this.headings = true;
    } else {
      title = page = end = -1;
      details.clear();
      this.headings = headings ?? _looksLikeHeadings();
    }
  }

  final SongbookSheet sheet;
  late final bool headings;

  int title = -1;
  int page = -1;
  int end = -1;
  final details = <IndexField, int>{};

  bool _taken(int c) =>
      c == title || c == page || c == end || details.containsValue(c);

  /// Finds columns by their headings. Returns whether the first row is
  /// headings: it has a plain title heading, or a page heading over pages.
  bool _findNamed({bool? sure}) {
    final head = [for (final c in sheet.rows.first) _plain(c)];
    int find(List<List<String>> names) {
      for (final group in names) {
        final at = head.indexWhere(group.contains);
        if (at >= 0) return at;
      }
      return -1;
    }

    title = find(_titles);
    page = find(_starts);
    end = find(_ends);
    for (final MapEntry(key: field, value: names) in _details.entries) {
      final at = head.indexWhere(names.contains);
      if (at >= 0) details[field] = at;
    }
    if (title < 0 && page < 0 && end < 0) return false;
    if (sure ?? false) return true;
    // A piece may be called "Start": its row has a page in it, or the
    // column holds titles.
    return sheet.rows.first.any(
          (c) => _titles.first.contains(c.trim().toLowerCase()),
        ) ||
        page >= 0 &&
            _mostly(page, _pageCell, from: 1) &&
            !sheet.rows.first.any((c) => _pageCell.hasMatch(c.trim()));
  }

  /// Headings we don't know: no digits, above a column of pages.
  bool _looksLikeHeadings() {
    if (sheet.rows.length < 2) return false;
    if (sheet.rows.first.any(_digit.hasMatch)) return false;
    return sheet.columns.any(
      (c) => sheet.cell(0, c).isNotEmpty && _mostly(c, _pageCell, from: 1),
    );
  }

  /// Whether more than half of column [c]'s cells match [what], empty ones
  /// aside.
  bool _mostly(int c, RegExp what, {int? from}) {
    var cells = 0;
    var hits = 0;
    for (var r = from ?? (headings ? 1 : 0); r < sheet.rows.length; r++) {
      final v = sheet.cell(r, c);
      if (v.isEmpty) continue;
      cells++;
      if (what.hasMatch(v)) hits++;
    }
    return cells > 0 && hits * 2 > cells;
  }

  bool _anyPage(int c) => [
    for (var r = headings ? 1 : 0; r < sheet.rows.length; r++) sheet.cell(r, c),
  ].any(_digit.hasMatch);

  bool _isPages(int c) => c < sheet.width && _mostly(c, _pageCell);

  /// A free column of words.
  bool _isText(int c) =>
      c < sheet.width &&
      !_taken(c) &&
      sheet.columns.contains(c) &&
      !_isPages(c);

  /// Whether column [c] holds the last pages of the pieces starting in
  /// [page]: whole numbers that don't come before them.
  bool _isEnd(int c) {
    if (!sheet.columns.contains(c) || _taken(c)) return false;
    var both = 0;
    var after = 0;
    for (var r = headings ? 1 : 0; r < sheet.rows.length; r++) {
      final last = sheet.cell(r, c);
      if (last.isEmpty) continue;
      if (!_wholeNumber.hasMatch(last)) return false;
      final first = sheet.cell(r, page);
      if (!_wholeNumber.hasMatch(first)) continue;
      both++;
      if ((int.tryParse(last) ?? 0) >= (int.tryParse(first) ?? 0)) after++;
    }
    // A row or two may have its pages mixed up.
    return both > 0 && after * 4 >= both * 3;
  }

  IndexLayout layout() {
    final named = title >= 0 || page >= 0 || end >= 0;
    // Title, pages, composer, unless the pages are clearly elsewhere.
    final usual =
        _isPages(1) ||
        _anyPage(1) && !sheet.columns.any((c) => c > 1 && _isPages(c));
    final columns = sheet.columns;
    if (title < 0) {
      title = !named && usual
          ? 0
          : columns.firstWhere(_isText, orElse: () => 0);
      if (title == page || title == end) title = -1;
    }
    if (page < 0) {
      bool free(int c) => !_taken(c) && _isPages(c);
      page = !named && usual
          ? 1
          : columns.firstWhere(
              (c) => c > title && free(c),
              orElse: () => columns.firstWhere(free, orElse: () => -1),
            );
      if (page >= 0 && end < 0 && _isEnd(page + 1)) end = page + 1;
    }
    if (!details.containsKey(IndexField.composer)) {
      final at = _composer(named: named);
      if (at >= 0) details[IndexField.composer] = at;
    }
    return IndexLayout(
      headings: headings,
      fields: [for (var c = 0; c < sheet.width; c++) _fieldOf(c)],
    );
  }

  /// The composer's column when no heading says so, or -1: the one after
  /// title and pages. With a plain "Title" heading, columns we don't know
  /// stay unused instead.
  int _composer({required bool named}) {
    final heading = named ? _plain(sheet.cell(0, title)) : '';
    if (title < 0 || _titles.first.contains(heading)) return -1;
    if (title == 0 && page == 1) {
      if (end == 2) return !named && _isText(3) ? 3 : -1;
      return _isText(2) ? 2 : -1;
    }
    if (named) return -1;
    return sheet.columns.firstWhere(
      (c) => c > title && _isText(c),
      orElse: () => -1,
    );
  }

  IndexField _fieldOf(int c) {
    if (c == title) return IndexField.title;
    if (c == page) {
      final ranges = [
        for (var r = headings ? 1 : 0; r < sheet.rows.length; r++)
          if (_range.hasMatch(sheet.cell(r, c))) r,
      ];
      return ranges.isEmpty ? IndexField.start : IndexField.pages;
    }
    if (c == end) return IndexField.end;
    for (final MapEntry(key: field, value: at) in details.entries) {
      if (at == c) return field;
    }
    return IndexField.skip;
  }
}
