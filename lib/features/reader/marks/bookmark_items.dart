import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';
import '../annotation/ink/ink_model.dart';
import '../annotation/layers/score_layers.dart';
import 'score_marks.dart';
import 'score_marks_json.dart';

/// Items [syncBookmarkItems] put in the Trash (by uid), rather than the user.
final _putAway = <String>{};

/// Brings the library's items in line with score [marks.id]'s bookmarks,
/// after any change to them:
///
/// - a bookmark with "Own item" on and no item yet gets one, starting with
///   the score's ink and marks on its pages;
/// - an item follows its bookmark's title and pages;
/// - an item whose bookmark was deleted or had "Own item" turned off goes
///   to the Trash, and comes back if that's undone;
/// - an item the user deleted stays deleted ([hasOwnItem]).
///
/// Items can't hold items of their own, so an item's bookmarks are left
/// alone.
void syncBookmarkItems(ScoreMarks marks) {
  final library = Library.shared;
  final score = library.tryById(marks.id);
  if (score == null || score.isItem || library.isTrashed(score.id)) return;
  final kept = <String>{};
  final changed = <Score>[];
  var created = false;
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
    } else if (item.title != b.title ||
        item.from != b.start ||
        item.to != b.last) {
      changed.add(
        item.copyWith(
          title: b.title,
          from: b.start,
          to: b.last,
          pages: b.last - b.start + 1,
        ),
      );
    }
    kept.add(b.item);
  }
  for (final uid in kept) {
    final item = _putAway.remove(uid) ? library.scoreByUid(uid) : null;
    if (item != null && library.isTrashed(item.id)) library.recover(item.id);
  }
  if (changed.isNotEmpty) library.updateAll(changed);
  final gone = [
    for (final i in library.itemsOf(score))
      if (!kept.contains(i.uid)) i,
  ];
  if (gone.isNotEmpty) {
    _putAway.addAll([for (final i in gone) i.uid]);
    library.trashScores([for (final i in gone) i.id]);
  }
  // Save the new items' uids on their bookmarks.
  if (created) AppStorage.write('marks/${marks.id}', marksToJson(marks));
}

/// Whether [b] is an item of its own: not when that item was deleted.
bool hasOwnItem(Bookmark b) =>
    b.ownItem && (b.item.isEmpty || liveItemOf(b) != null);

/// The item made from [b], if the library has it (not in the Trash).
Score? liveItemOf(Bookmark b) {
  final item = b.item.isEmpty ? null : Library.shared.scoreByUid(b.item);
  return item == null || Library.shared.isTrashed(item.id) ? null : item;
}

/// Turns [b]'s own item on or off. On again after its item was deleted, it
/// gets a new one. Call [ScoreMarks.changed] after.
void setOwnItem(Bookmark b, {required bool on}) {
  if (on &&
      b.item.isNotEmpty &&
      liveItemOf(b) == null &&
      !_putAway.contains(b.item)) {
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
  for (final b in marks.bookmarks) {
    if (b.item == item.uid && b.title != title) {
      b.title = title;
      marks.changed();
    }
  }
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
