import 'dart:math' as math;

import '../../../core/models/score.dart';
import '../annotation/ink/ink_model.dart';
import '../practice/practice_cues.dart';
import 'score_marks.dart';

/// Where the pages of a bookmark or piece went, that were [from]–[last]
/// before a page edit ([order] lists, for each new page, the old page it
/// shows). Its pages that were deleted, or moved well away from the rest,
/// are left out, and so is a copy of one apart from them (also by pages
/// inserted between); null when none is left.
({int start, int end})? movedRange(int from, int last, List<int?> order) {
  bool own(int? page) => page != null && page >= from && page <= last;
  final all = {...order.where(own)}.length;
  ({int start, int end})? best;
  var (most, least, bestInOrder) = (0, 0, false);
  for (var start = 0; start < order.length; start++) {
    if (!own(order[start])) continue;
    final apart = start == 0 || !own(order[start - 1]);
    if (most == all && least == 0 && (bestInOrder || !apart)) continue;
    // From here on: the piece's pages, and those of other music between.
    final pages = <int>{};
    var (between, gap) = (0, 0);
    // Each page after the one before it, or beside a copy of itself.
    var (inOrder, before) = (true, -1);
    for (var i = start; i < order.length && pages.length < all; i++) {
      final page = order[i];
      if (page == null) continue;
      if (!own(page)) {
        if (++gap > all) break;
        continue;
      }
      between += gap;
      gap = 0;
      if (page < before || page == before && order[i - 1] != page) {
        inOrder = false;
      }
      before = page;
      if (!pages.add(page)) continue;
      // Of those with as many pages, the one still in order, unless it only
      // leaves out copies right before it; else with the least between.
      if (pages.length > most ||
          pages.length == most &&
              (inOrder == bestInOrder
                  ? between < least
                  : inOrder && (apart || between < least))) {
        (most, least, bestInOrder) = (pages.length, between, inOrder);
        best = (
          start: start,
          end: inOrder ? i : _endInOrder(order, start, pages) ?? i,
        );
      }
    }
  }
  return best;
}

/// Where the last of [pages] is when they follow each other in order from
/// [start] on, with copies of them in between; null if they don't, or other
/// music comes first.
int? _endInOrder(List<int?> order, int start, Set<int> pages) {
  final left = [...pages]..sort();
  for (var i = start; i < order.length; i++) {
    final page = order[i];
    if (page != null && !pages.contains(page)) return null;
    if (page != left.first) continue;
    left.removeAt(0);
    if (left.isEmpty) return i;
  }
  return null;
}

/// The page order of a piece that began on page [oldStart] of its book and
/// now begins on [start], as `remapPages` takes it: for each page from
/// [start] on, the page of the piece it was. [order] is the book's.
///
/// It runs on to the book's end, so what's kept for pages the piece no
/// longer shows is there again if it gets them back. Given how many pages
/// the book had ([count]), what's kept for those before its start
/// ([restartedOrder]) goes along too.
List<int?> pieceOrder(
  List<int?> order,
  int start,
  int oldStart, {
  int count = 0,
}) => [
  for (final page in order.skip(start))
    if (page == null || page < oldStart && count == 0)
      null
    else
      count == 0 ? page - oldStart : (page - oldStart) % count,
  if (count > 0)
    for (final page in order.take(start))
      if (page == null) null else (page - oldStart) % count,
];

/// [pieceOrder] when only the piece's start moved, in a book of [count]
/// pages that stay as they are. What's on pages before the new start goes
/// after the book's last page, out of sight, and is there again if the
/// start moves back.
List<int?> restartedOrder(int count, int start, int oldStart) => [
  for (var i = 0; i < count; i++) (i + start - oldStart) % count,
];

/// How [piece] follows the page edit [order] of its book, which [had] so
/// many pages: where it is then, and what [movePiecePages] takes. Null when
/// it loses all its pages.
({int from, int to, List<int?> shown, List<int?> own, int most})? pieceMove(
  Score piece,
  List<int?> order,
  int had,
) {
  final at = movedRange(piece.from, piece.to, order);
  if (at == null) return null;
  return (
    from: at.start,
    to: at.end,
    shown: pieceOrder(order, at.start, piece.from),
    own: pieceOrder(order, at.start, piece.from, count: had),
    most: math.max(at.end - at.start + 1, piece.pages),
  );
}

/// Moves piece [id]'s own ink, marks and audio page turns along with its
/// pages, when the [pages] it shows moved ([order]: see [pieceOrder] and
/// [restartedOrder]). [cues] is the order for the page turns, if another.
/// [pages] counts those shown before the move too, if that was more. False
/// when nothing had to move.
bool movePiecePages(int id, List<int?> order, int pages, {List<int?>? cues}) {
  if (!pieceMoves(order, pages, () => storedPages(id))) return false;
  ScoreInk.of(id).remapPages(order);
  ScoreMarks.of(id).remapPages(order);
  PracticeCues.remapPages(id, cues ?? order);
  return true;
}

/// Whether [movePiecePages] has anything to move, in a piece with something
/// on the [stored] pages.
bool pieceMoves(List<int?> order, int pages, Set<int> Function() stored) {
  var still = 0;
  while (still < order.length && order[still] == still) {
    still++;
  }
  // A songbook has hundreds of pieces, most of them not touched.
  return still < pages ||
      still < order.length &&
          stored().any(
            (p) => p < order.length ? order[p] != p : order.contains(p),
          );
}

/// The pages piece [id] has anything on, those it no longer shows too.
/// Without what was [measured] from them, as after [ScoreMarks.dropMeasured],
/// if that's false.
Set<int> storedPages(int id, {bool measured = true}) {
  final marks = ScoreMarks.of(id);
  return {
    for (final MapEntry(:key, :value) in ScoreInk.of(id).pages.entries)
      if (value.isNotEmpty) key,
    for (final b in marks.bookmarks) ...[b.start, b.last],
    for (final l in marks.links) ...[l.from, l.to],
    for (final b in marks.buttons) b.page,
    for (final n in marks.notes) ?n.page,
    for (final p in marks.pastes) ...[p.from, p.page],
    for (final c in marks.cuts) c.page,
    ...marks.noStops,
    for (final m in [
      if (measured) ...[marks.zones, marks.crops, marks.angles],
      marks.splits,
      marks.zooms,
      marks.landscapeZooms,
    ])
      ...m.keys,
    ...PracticeCues.pagesOf(id),
  };
}
