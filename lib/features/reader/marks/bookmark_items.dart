import 'dart:math' as math;

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../annotation/ink/ink_model.dart';
import '../annotation/layers/score_layers.dart';
import 'piece_pages.dart';
import 'score_marks.dart';
import 'score_marks_json.dart';
import 'score_openers.dart';

/// Items [syncBookmarkItems] put in the Trash (by uid), rather than the user.
final _putAway = <String>{};

/// Brings the library's items in line with score [marks.id]'s bookmarks,
/// after any change to them:
///
/// - a bookmark with "Own item" on and no item yet gets one, starting with
///   the score's ink and marks on its pages;
/// - an item follows its bookmark's title and pages, and its own ink and
///   marks stay on their pages ([order]: the page edit that moved them, of a
///   score that [had] so many pages, see [ScoreMarks.remapPages]);
/// - an item whose bookmark was deleted or had "Own item" turned off goes
///   to the Trash, and comes back if that's undone;
/// - an item the user deleted stays deleted ([hasOwnItem]), but still
///   follows its pages through a page edit, for when it's recovered;
/// - an item recovered from the Trash (here or on another device) after its
///   bookmark went gets one again.
///
/// Items can't hold items of their own, so an item's bookmarks are left
/// alone.
void syncBookmarkItems(ScoreMarks marks, {List<int?>? order, int had = 0}) {
  final library = Library.shared;
  final score = library.tryById(marks.id);
  if (score == null || score.isItem || library.isTrashed(score.id)) return;
  final kept = <String>{};
  final changed = <Score>[];
  final moved = <void Function()>[];
  final openers = <String, PageMove>{
    if (order != null) score.uid: pageMove(order),
  };
  var created = _adopt(score, marks);
  for (final b in marks.bookmarks) {
    if (!b.ownItem) continue;
    final item = b.item.isEmpty ? null : library.scoreByUid(b.item);
    if (b.item.isEmpty) {
      b.item = _makeItem(score, b, marks).uid;
      created = true;
    } else if (item == null) {
      continue;
    } else if (library.isTrashed(item.id) && !_putAway.contains(b.item)) {
      continue;
    } else {
      final pages = b.last - b.start + 1;
      if (item.title != b.title || item.from != b.start || item.to != b.last) {
        changed.add(
          item.copyWith(
            title: b.title,
            from: b.start,
            to: b.last,
            pages: pages,
          ),
        );
      }
      if (order != null || item.from != b.start) {
        final (start, was) = (b.start, item.from);
        final count = math.max(score.pages, math.max(b.last, was) + 1);
        // Page turns to pages it no longer shows would turn past its end.
        final shown = pieceOrder(
          order ?? List.generate(count, (p) => p),
          start,
          was,
        );
        final own = order == null
            ? restartedOrder(count, start, was)
            : pieceOrder(order, start, was, count: had);
        final to = pageMove(shown);
        // A button to the piece's first page opens it where it starts now.
        openers[item.uid] = order == null ? (p) => p == 0 ? 0 : to(p) : to;
        final most = math.max(pages, item.pages);
        moved.add(() => movePiecePages(item.id, own, most, cues: shown));
      }
    }
    kept.add(b.item);
  }
  for (final uid in kept) {
    final item = _putAway.remove(uid) ? library.scoreByUid(uid) : null;
    if (item != null && library.isTrashed(item.id)) library.recover(item.id);
  }
  if (changed.isNotEmpty) library.updateAll(changed);
  for (final move in moved) {
    move();
  }
  if (order != null) _moveTrashed(score, order, had, kept, openers);
  final gone = [
    for (final i in library.itemsOf(score))
      if (!kept.contains(i.uid)) i,
  ];
  marks.ownedPieces
    ..clear()
    ..addAll(kept);
  if (gone.isNotEmpty) {
    _putAway.addAll([for (final i in gone) i.uid]);
    library.trashScores([for (final i in gone) i.id]);
  }
  // Save the new items' uids on their bookmarks, and new bookmarks.
  if (created) marks.saveMarks();
  moveOpeners(openers);
}

/// The page edit [order] of [book], which [had] so many pages, for its
/// pieces in the Trash (but those in [live]): each still shows its own
/// music, with what's on it, once it's recovered. One that lost all its
/// pages stays as it was, for the earlier version that has them. Adds their
/// moves to [openers].
void _moveTrashed(
  Score book,
  List<int?> order,
  int had,
  Set<String> live,
  Map<String, PageMove> openers,
) {
  final changed = <Score>[];
  for (final item in Library.shared.trashedItemsOf(book)) {
    if (live.contains(item.uid)) continue;
    final move = pieceMove(item, order, had);
    if (move == null) continue;
    final (:from, :to, :shown, :own, :most) = move;
    openers[item.uid] = pageMove(shown);
    if (movePiecePages(item.id, own, most, cues: shown) ||
        from != item.from ||
        to != item.to) {
      changed.add(
        item.copyWith(
          from: from,
          to: to,
          pages: to - from + 1,
          annotated: !ScoreInk.of(item.id).isEmpty,
        ),
      );
    }
  }
  Library.shared.updateTrashedItems(changed);
}

/// Has [book]'s pieces in the Trash follow its pages when a sync changes
/// them: [order] has, for each new page, the old one it was.
void moveTrashedPieces(Score book, List<int?> order) =>
    _moveTrashed(book, order, book.pages, const {}, {});

/// The uids of the items made from [marks]' bookmarks.
Set<String> pieceUids(ScoreMarks marks) => {
  for (final b in marks.bookmarks)
    if (b.ownItem && b.item.isNotEmpty) b.item,
};

/// The items of [score] that came back without a bookmark ([marks]) of
/// theirs, rather than having just lost it.
List<Score> strayPieces(Score score, ScoreMarks marks) {
  final owned = {...marks.ownedPieces, ...pieceUids(marks)};
  return [
    for (final i in Library.shared.itemsOf(score))
      if (!owned.contains(i.uid)) i,
  ];
}

/// Gives [score]'s stray pieces their bookmarks now. Before its pages
/// change: later, they'd get them with the page numbers of before, and
/// their ink would stay behind.
void adoptStrayPieces(Score score) {
  final marks = ScoreMarks.of(score.id);
  if (strayPieces(score, marks).isNotEmpty) marks.changed();
}

/// Whether a piece in the library isn't as its bookmark in [marks] says, or
/// was never made: it or its book was in the Trash while that was edited.
bool piecesBehind(ScoreMarks marks) => marks.bookmarks.any((b) {
  if (!b.ownItem) return false;
  if (b.item.isEmpty) return true;
  final item = liveItemOf(b);
  return item != null &&
      (item.title != b.title || item.from != b.start || item.to != b.last);
});

/// Recovers score [id] from the Trash, and brings its pieces, or the piece
/// it is, in line with the bookmarks they were made from.
void recoverScore(int id) {
  final library = Library.shared..recover(id);
  final score = library.liveScore(id);
  final book = score == null ? null : library.parentOf(score) ?? score;
  if (book == null || book.isItem || library.isTrashed(book.id)) return;
  final marks = ScoreMarks.of(book.id);
  if (piecesBehind(marks)) marks.changed();
}

/// Gives each of [strayPieces] its bookmark back, or a new one. False when
/// there are none.
bool _adopt(Score score, ScoreMarks marks) {
  final stray = strayPieces(score, marks);
  for (final i in stray) {
    final had = marks.bookmarks.where((b) => b.item == i.uid).firstOrNull;
    if (had != null) {
      had.ownItem = true;
      continue;
    }
    // The book may have lost pages since.
    final last = math.max(0, score.pages - 1);
    final start = i.from.clamp(0, last);
    final end = i.to.clamp(start, last);
    marks.bookmarks.add(
      Bookmark(
        title: i.title,
        start: start,
        end: end == start ? null : end,
        color: markColors[marks.bookmarks.length % markColors.length],
        ownItem: true,
        item: i.uid,
      ),
    );
  }
  return stray.isNotEmpty;
}

/// Whether [b] is an item of its own: not when that item was deleted.
bool hasOwnItem(Bookmark b) =>
    b.ownItem && (b.item.isEmpty || liveItemOf(b) != null || _comesBack(b));

/// [b]'s item is in the Trash only because it was turned off: on again, it
/// comes back with [ScoreMarks.changed].
bool _comesBack(Bookmark b) =>
    _putAway.contains(b.item) && Library.shared.scoreByUid(b.item) != null;

/// The item made from [b], if the library has it (not in the Trash).
Score? liveItemOf(Bookmark b) {
  final item = b.item.isEmpty ? null : Library.shared.scoreByUid(b.item);
  return item == null || Library.shared.isTrashed(item.id) ? null : item;
}

/// Turns [b]'s own item on or off. On again after its item was deleted, it
/// gets a new one. Call [ScoreMarks.changed] after.
void setOwnItem(Bookmark b, {required bool on}) {
  if (on && b.item.isNotEmpty && liveItemOf(b) == null && !_comesBack(b)) {
    b.item = '';
  }
  b.ownItem = on;
}

/// Renames the bookmark item [item] was made from to [title] (after its
/// title was changed in its details), so the two keep the same name.
void renameItemBookmark(Score item, String title) {
  final parent = Library.shared.parentOf(item);
  if (parent == null) return;
  final marks = ScoreMarks.of(parent.id);
  var renamed = false;
  for (final b in marks.bookmarks) {
    if (b.item == item.uid && b.title != title) {
      b.title = title;
      renamed = true;
    }
  }
  // After the loop: it may add bookmarks.
  if (renamed) marks.changed();
}

/// Adds the item for bookmark [b] of [score], with a copy of the ink and
/// marks on its pages (its own from then on).
Score _makeItem(Score score, Bookmark b, ScoreMarks marks) {
  final item = Library.shared.addItem(
    score,
    title: b.title,
    from: b.start,
    to: b.last,
  );
  final order = [for (var p = b.start; p <= b.last; p++) p];
  final from = ScoreInk.of(score.id);
  final ink = ScoreInk.of(item.id);
  ink.pages
    ..clear()
    ..addAll(from.pages);
  ink
    ..remapPages(order)
    ..copyOwnLayers(from)
    ..saveLayers();
  final copy = ScoreMarks.of(item.id)..copyFrom(marks);
  // The book's own bookmarks stay with the book.
  copy.bookmarks.removeWhere((x) => x.ownItem || x.item.isNotEmpty);
  // So do its notes about the whole score.
  copy.notes.removeWhere((n) => n.page == null);
  copy.remapPages(order);
  return Library.shared.byId(item.id);
}
