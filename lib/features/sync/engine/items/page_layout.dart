import '../../../../core/library/file_hash.dart';
import '../../../../core/library/page_ids.dart';
import '../../../../core/models/score_section.dart';
import '../../../reader/marks/piece_pages.dart' show movedRange;
import '../../model/snapshot.dart';

/// Which page is which in a score: the permanent ids of the pages of its
/// PDF ([PageIds]), counted from the page it starts on ([from], for a piece
/// of a book). What a piece keeps for pages it doesn't show, those of the
/// rest of its book, runs on after its own.
class PageLayout {
  PageLayout(this.ids, {this.from = 0});

  /// The pages of the PDF, in order.
  final List<String> ids;
  final int from;

  late final Map<String, int> _at = {for (final (i, id) in ids.indexed) id: i};

  int get length => ids.length;

  /// The id of the score's page [index] (0-based). Past the last page
  /// there's none: a stand-in that says so.
  String idAt(int index) => index < 0 || index >= ids.length
      ? '+$index'
      : ids[(from + index) % ids.length];

  /// Where page [id] is in the score; null when it isn't there.
  int? indexOf(String id) {
    if (id.startsWith('+')) {
      final i = int.parse(id.substring(1));
      return i >= ids.length ? i : null;
    }
    final i = _at[id];
    return i == null ? null : (i - from) % ids.length;
  }

  bool has(String id) => indexOf(id) != null;

  /// The ids of pages [start] to [end].
  List<String> range(int start, int end) => [
    for (var i = start; i <= end; i++) idAt(i),
  ];

  /// Where the pages [of] are now, when they were one after another: like
  /// a page edit would move a bookmark or piece on them. Null when none is
  /// left.
  ({int start, int end})? find(List<String> of) {
    if (of.isEmpty) return null;
    final first = indexOf(of.first);
    if (first != null &&
        of.indexed.every((e) => indexOf(e.$2) == first + e.$1)) {
      return (start: first, end: first + of.length - 1);
    }
    final own = {for (final (i, id) in of.indexed) id: i};
    return movedRange(0, of.length - 1, [
      for (var i = 0; i < ids.length; i++) own[idAt(i)] ?? of.length + i,
    ]);
  }

  PageLayout startingAt(int from) => PageLayout(ids, from: from);

  bool sameAs(PageLayout o) =>
      from == o.from &&
      (identical(ids, o.ids) ||
          ids.length == o.ids.length &&
              ids.indexed.every((e) => o.ids[e.$1] == e.$2));
}

/// The layout of [s], one of [scores] (by uid).
PageLayout layoutOf(SideScore s, Map<String, SideScore> scores) {
  final data = _document(s);
  final item = data['item'];
  if (item is! Map) return PageLayout(pageIdsOf(s));
  final (from, to) = (item['from'] as int? ?? 0, item['to'] as int? ?? 0);
  final book = scores[s.parent];
  return PageLayout(
    book != null && !book.isItem
        ? pageIdsOf(book)
        : [for (var i = 0; i <= to; i++) '${s.parent}.$i'],
    from: from,
  );
}

/// The ids of the pages of [book]'s PDF.
List<String> pageIdsOf(SideScore book) {
  final data = _document(book);
  final pages = data['pages'] as int? ?? 0;
  if (PageIds.read(data.cast(), pages) case final ids?) return ids;
  final hash = documentHash(data);
  return hash.isEmpty
      ? [for (var i = 0; i < pages; i++) '${book.uid}.$i']
      : PageIds.of(hash, pages);
}

/// What tells the document in [data] from others: its PDF's hash (also of
/// one that's missing there), or the bundled score it is. '' when that
/// isn't known.
String documentHash(Map<Object?, Object?> data) {
  if (data['asset'] case final String asset) {
    return hashBytes(asset.codeUnits);
  }
  return (FileRef.inData(data, 'pdf') ?? FileRef.inData(data, missingFile))
          ?.hash ??
      '';
}

/// Under which key a part names the file it should have, on a side that's
/// missing it.
const missingFile = 'missing';

Map<Object?, Object?> _document(SideScore s) =>
    (s.sections[ScoreSection.document]?.data as Map?) ?? const {};
