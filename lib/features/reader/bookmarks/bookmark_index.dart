import '../browse/index_collation.dart';
import '../marks/score_marks.dart';

/// How the Bookmarks popover orders a score's bookmarks.
enum BookmarkSort { page, title, recent }

/// What the Bookmarks popover remembers per score for the session: the
/// sort picked and the bookmarks opened from it, newest first.
class BookmarkBrowse {
  static final _of = <int, BookmarkBrowse>{};

  /// Score [scoreId]'s, kept while the app runs.
  static BookmarkBrowse of(int scoreId) =>
      _of.putIfAbsent(scoreId, BookmarkBrowse.new);

  BookmarkSort sort = BookmarkSort.page;
  final List<Bookmark> _recent = [];

  /// The most remembered.
  static const keep = 20;

  /// Opened bookmarks still in [bookmarks], newest first.
  List<Bookmark> recent(List<Bookmark> bookmarks) => [
    for (final b in _recent)
      if (bookmarks.contains(b)) b,
  ];

  void opened(Bookmark b) {
    _recent
      ..remove(b)
      ..insert(0, b);
    if (_recent.length > keep) _recent.removeLast();
  }
}

/// One line of the Bookmarks popover's list.
sealed class BookmarkEntry {
  const BookmarkEntry();
}

/// "Recently opened", over the bookmarks opened last.
class RecentHeading extends BookmarkEntry {
  const RecentHeading();
}

/// An index letter, over the titles that start with it (title sort).
class LetterHeading extends BookmarkEntry {
  const LetterHeading(this.letter);
  final String letter;
}

/// "Go to page …", for a search that is a page number (0-based [page]).
class GoToPageEntry extends BookmarkEntry {
  const GoToPageEntry(this.page);
  final int page;
}

class BookmarkRowEntry extends BookmarkEntry {
  const BookmarkRowEntry(this.bookmark);
  final Bookmark bookmark;
}

/// More bookmarks than this and the list leads with the recent ones.
const recentAboveFrom = 8;

/// How many recent bookmarks lead the list.
const recentAbove = 3;

/// The 0-based page a search for [query] names ("45"), if the book has it.
int? pageQuery(String query, int pageCount) {
  final q = query.trim();
  if (!RegExp(r'^\d{1,5}$').hasMatch(q)) return null;
  final page = int.parse(q);
  return page >= 1 && page <= pageCount ? page - 1 : null;
}

/// Whether every word of [query] is in [b]'s title or [composer],
/// ignoring case and accents.
bool bookmarkMatches(Bookmark b, String composer, String query) {
  final hay = sortKey('${b.title} $composer');
  return sortKey(query)
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .every(hay.contains);
}

/// Those of [bookmarks] on the score's [pageCount] pages. A piece also keeps
/// the ones on pages it no longer shows, for when it gets them back.
List<Bookmark> bookmarksShown(List<Bookmark> bookmarks, int pageCount) => [
  for (final b in bookmarks)
    if (b.start < pageCount) b,
];

/// The bookmark [page] (0-based) is in: the one covering fewest pages.
Bookmark? bookmarkAt(List<Bookmark> bookmarks, int page) {
  Bookmark? best;
  for (final b in bookmarks) {
    if (page < b.start || page > b.last) continue;
    if (best == null || b.last - b.start < best.last - best.start) best = b;
  }
  return best;
}

/// The list's lines for [query] and [sort]. A search lists matches only
/// (titles that start with it first, then by page), led by "Go to page"
/// when it's a page number. Otherwise every bookmark in [sort] order, led
/// by up to [recentAbove] of [recent] when there are many, and with
/// index letters when sorted by title.
List<BookmarkEntry> bookmarkEntries({
  required List<Bookmark> bookmarks,
  required String query,
  required BookmarkSort sort,
  required List<Bookmark> recent,
  required int pageCount,
  required String Function(Bookmark) composerOf,
}) {
  int byPage(Bookmark a, Bookmark b) =>
      a.start != b.start ? a.start - b.start : a.last - b.last;
  final q = query.trim();
  if (q.isNotEmpty) {
    final key = sortKey(q);
    int starts(Bookmark b) => sortKey(b.title).startsWith(key) ? 0 : 1;
    final found =
        [
          for (final b in bookmarks)
            if (bookmarkMatches(b, composerOf(b), q)) b,
        ]..sort(
          (a, b) =>
              starts(a) - starts(b) != 0 ? starts(a) - starts(b) : byPage(a, b),
        );
    return [
      if (pageQuery(q, pageCount) case final p?) GoToPageEntry(p),
      for (final b in found) BookmarkRowEntry(b),
    ];
  }
  final out = <BookmarkEntry>[];
  if (sort == BookmarkSort.recent) {
    return [for (final b in recent) BookmarkRowEntry(b)];
  }
  if (bookmarks.length > recentAboveFrom && recent.isNotEmpty) {
    out
      ..add(const RecentHeading())
      ..addAll([for (final b in recent.take(recentAbove)) BookmarkRowEntry(b)]);
  }
  if (sort == BookmarkSort.page) {
    return out..addAll([
      for (final b in [...bookmarks]..sort(byPage)) BookmarkRowEntry(b),
    ]);
  }
  final sorted = [...bookmarks]
    ..sort((a, b) => compareIndexed(a.title, b.title));
  String? letter;
  for (final b in sorted) {
    final l = indexLetter(b.title);
    if (l != letter) out.add(LetterHeading(letter = l));
    out.add(BookmarkRowEntry(b));
  }
  return out;
}
