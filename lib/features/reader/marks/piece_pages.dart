import '../annotation/ink/ink_model.dart';
import '../practice/practice_cues.dart';
import 'score_marks.dart';

/// Where the pages of a bookmark or piece went, that were [from]–[last]
/// before a page edit ([order] lists, for each new page, the old page it
/// shows). Its pages that were deleted, or moved well away from the rest,
/// are left out; null when none is left.
({int start, int end})? movedRange(int from, int last, List<int?> order) {
  bool own(int? page) => page != null && page >= from && page <= last;
  final seen = <int>{};
  final at = [
    for (final (i, page) in order.indexed)
      if (own(page) && seen.add(page!)) i,
  ];
  ({int start, int end})? best;
  var most = 0;
  var first = 0;
  for (var i = 0; i < at.length; i++) {
    if (i + 1 < at.length) {
      // Pages of other music between this one and the next.
      final between = order
          .getRange(at[i] + 1, at[i + 1])
          .where((page) => page != null && !own(page))
          .length;
      if (between <= at.length) continue;
    }
    if (i + 1 - first > most) {
      most = i + 1 - first;
      best = (start: at[first], end: at[i]);
    }
    first = i + 1;
  }
  return best;
}

/// The page order of a piece that began on page [oldStart] of its book and
/// now begins on [start], as `remapPages` takes it: for each page from
/// [start] on, the page of the piece it was. [order] is the book's.
///
/// It runs on to the book's end, so what's kept for pages the piece no
/// longer shows is there again if it gets them back.
List<int?> pieceOrder(List<int?> order, int start, int oldStart) => [
  for (final page in order.skip(start))
    page == null || page < oldStart ? null : page - oldStart,
];

/// [pieceOrder] when only the piece's start moved, in a book of [count]
/// pages that stay as they are. What's on pages before the new start goes
/// after the book's last page, out of sight, and is there again if the
/// start moves back.
List<int?> restartedOrder(int count, int start, int oldStart) => [
  for (var i = 0; i < count; i++) (i + start - oldStart) % count,
];

/// Moves piece [id]'s own ink, marks and audio page turns along with its
/// pages, when the [pages] it shows moved ([order]: see [pieceOrder] and
/// [restartedOrder]). [cues] is the order for the page turns, if another.
void movePiecePages(int id, List<int?> order, int pages, {List<int?>? cues}) {
  if (order.take(pages).indexed.every((e) => e.$1 == e.$2)) return;
  ScoreInk.of(id).remapPages(order);
  ScoreMarks.of(id).remapPages(order);
  PracticeCues.remapPages(id, cues ?? order);
}
