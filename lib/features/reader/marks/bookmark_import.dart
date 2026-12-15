import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import 'score_marks.dart';
import 'songbook_index.dart';

export 'songbook_index.dart' show IndexRow;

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

/// Adds [rows] to [marks] as bookmarks that are items, then gives each
/// item its row's details. Returns how many were added. In a score window
/// the main app makes the items and gives them their details (see
/// [ScoreMarks.relay]).
int addSongbookItems(ScoreMarks marks, List<IndexRow> rows) {
  final first = marks.bookmarks.length;
  final added = [
    for (final (i, r) in rows.indexed)
      (_range(r.title, r.start, r.end, first + i)..ownItem = true),
  ];
  marks.bookmarks.addAll(added);
  final byIndex = {for (final (i, r) in rows.indexed) first + i: r};
  marks.bookmarksChanged(songbook: byIndex); // makes the items
  giveSongbookDetails(marks, byIndex);
  return added.length;
}

/// Gives the items made from [marks]' bookmarks the details of their
/// songbook [rows], by bookmark index.
void giveSongbookDetails(ScoreMarks marks, Map<int, IndexRow> rows) {
  final library = Library.shared;
  final details = <Score>[
    for (final MapEntry(key: i, value: r) in rows.entries)
      if (i < marks.bookmarks.length)
        if (library.scoreByUid(marks.bookmarks[i].item) case final item?)
          _withDetails(item, r),
  ];
  if (details.isNotEmpty) library.updateAll(details);
}

Score _withDetails(Score item, IndexRow r) => item.copyWith(
  composer: r.composer.isEmpty ? null : r.composer,
  era: r.genre.isEmpty ? null : r.genre,
  keySignature: r.key.isEmpty ? null : r.key,
  tags: r.tags.isEmpty ? null : {...item.tags, ...r.tags}.toList(),
);
