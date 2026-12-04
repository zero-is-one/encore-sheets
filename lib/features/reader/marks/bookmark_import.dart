import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import 'score_marks.dart';

/// Bookmarks for a PDF's outline entries ([title] on 0-based [page]): each
/// runs up to the page before the next entry, the last to the end of the
/// book ([pageCount] pages). Entries on the same page as the next one
/// cover just that page.
List<Bookmark> bookmarksFromOutline(
  List<({String title, int page})> entries,
  int pageCount,
) {
  // By page, keeping the outline's order on a page (sort isn't stable).
  final kept =
      [
        for (final (i, e) in entries.indexed)
          if (e.page >= 0 && e.page < pageCount) (i: i, e: e),
      ]..sort((a, b) {
        final byPage = a.e.page.compareTo(b.e.page);
        return byPage != 0 ? byPage : a.i.compareTo(b.i);
      });
  final sorted = [for (final k in kept) k.e];
  return [
    for (final (i, e) in sorted.indexed)
      _range(
        e.title,
        e.page,
        i + 1 < sorted.length ? sorted[i + 1].page - 1 : pageCount - 1,
        i,
      ),
  ];
}

Bookmark _range(String title, int start, int end, int i) => Bookmark(
  title: title.trim(),
  start: start,
  end: end > start ? end : null,
  color: markColors[i % markColors.length],
);

/// One row of a songbook index: a piece's title, pages and details.
typedef IndexRow = ({
  String title,
  int start,
  int end,
  String composer,
  String genre,
  String key,
  String reference,
  List<String> tags,
  List<String> labels,
});

/// The rows of a songbook index: CSV, semicolon-separated or tab-separated
/// text, one piece a line. Pages are as printed in the PDF, from 1: "12"
/// or "12-15". With a header line, columns are found by name (title,
/// pages or page, end, composer or artist, genre, key, reference, tags,
/// labels; tags and labels split at "|"); without one, they're title,
/// pages, composer. Rows without a title or a page in the book's
/// [pageCount] pages are left out.
List<IndexRow> parseSongbookIndex(String text, int pageCount) {
  final lines = [
    for (final l in text.replaceAll('\r\n', '\n').split('\n'))
      if (l.trim().isNotEmpty) l,
  ];
  if (lines.isEmpty) return const [];
  final sep = _separator(lines.first);
  final rows = [for (final l in lines) _cells(l, sep)];
  final head = [for (final c in rows.first) c.toLowerCase()];
  int find(List<String> names) => head.indexWhere(names.contains);
  final named = find(['title', 'name', 'song']) >= 0;
  final col = named
      ? (
          title: find(['title', 'name', 'song']),
          pages: find(['pages', 'page', 'start']),
          end: find(['end']),
          composer: find(['composer', 'composers', 'artist', 'artists']),
          genre: find(['genre', 'genres']),
          key: find(['key', 'keys']),
          reference: find(['reference', 'ref', 'number']),
          tags: find(['tags', 'tag']),
          labels: find(['labels', 'label']),
        )
      : (
          title: 0,
          pages: 1,
          end: -1,
          composer: 2,
          genre: -1,
          key: -1,
          reference: -1,
          tags: -1,
          labels: -1,
        );
  String at(List<String> row, int i) =>
      i >= 0 && i < row.length ? row[i].trim() : '';
  List<String> many(String v) => [
    for (final x in v.split('|'))
      if (x.trim().isNotEmpty) x.trim(),
  ];
  final out = <IndexRow>[];
  for (final row in rows.skip(named ? 1 : 0)) {
    final title = at(row, col.title);
    final pages = RegExp(r'(\d+)\s*(?:[-–]\s*(\d+))?')
        .firstMatch(at(row, col.pages));
    if (title.isEmpty || pages == null) continue;
    final start = int.parse(pages[1]!) - 1;
    final last =
        int.tryParse(pages[2] ?? '') ?? int.tryParse(at(row, col.end)) ?? 0;
    if (start < 0 || start >= pageCount) continue;
    out.add((
      title: title,
      start: start,
      end: (last - 1).clamp(start, pageCount - 1),
      composer: at(row, col.composer),
      genre: at(row, col.genre),
      key: at(row, col.key),
      reference: at(row, col.reference),
      tags: many(at(row, col.tags)),
      labels: many(at(row, col.labels)),
    ));
  }
  return out;
}

/// Adds [rows] to [marks] as bookmarks that are items, then gives each
/// item its row's details. Returns how many were added.
int addSongbookItems(ScoreMarks marks, List<IndexRow> rows) {
  final added = [
    for (final (i, r) in rows.indexed)
      (_range(r.title, r.start, r.end, marks.bookmarks.length + i)
        ..ownItem = true),
  ];
  marks.bookmarks.addAll(added);
  marks.changed(); // makes the items
  final library = Library.shared;
  final details = <Score>[
    for (final (i, b) in added.indexed)
      if (library.scoreByUid(b.item) case final item?)
        _withDetails(item, rows[i]),
  ];
  library.updateAll(details);
  return added.length;
}

Score _withDetails(Score item, IndexRow r) => item.copyWith(
  composer: r.composer.isEmpty ? null : r.composer,
  era: r.genre.isEmpty ? null : r.genre,
  keySignature: r.key.isEmpty ? null : r.key,
  subtitle: r.reference.isEmpty ? null : r.reference,
  tags: r.tags.isEmpty ? null : {...item.tags, ...r.tags}.toList(),
  labels: r.labels.isEmpty ? null : {...item.labels, ...r.labels}.toList(),
);

/// The separator [line] uses most: tab, semicolon or comma.
String _separator(String line) {
  final counts = {
    for (final s in ['\t', ';', ',']) s: s.allMatches(line).length,
  };
  final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
  return best.value == 0 ? ',' : best.key;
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
