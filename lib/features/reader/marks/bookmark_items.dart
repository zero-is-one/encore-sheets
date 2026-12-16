import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';
import '../annotation/ink/ink_model.dart';
import '../annotation/layers/score_layers.dart';
import 'score_marks.dart';
import 'score_marks_json.dart';

/// Brings the library's items in line with score [marks.id]'s bookmarks,
/// after any change to them:
///
/// - a bookmark with "Own item" on and no item yet gets one, starting with
///   the score's ink and marks on its pages;
/// - an item follows its bookmark's title and pages;
/// - an item whose bookmark was deleted or had "Own item" turned off goes
///   to the Trash.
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
    if (item == null || library.isTrashed(item.id)) {
      b.item = _makeItem(score, b, marks).uid;
      created = true;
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
  if (changed.isNotEmpty) library.updateAll(changed);
  final gone = [
    for (final i in library.itemsOf(score))
      if (!kept.contains(i.uid)) i.id,
  ];
  if (gone.isNotEmpty) library.trashScores(gone);
  // Save the new items' uids on their bookmarks.
  if (created) AppStorage.write('marks/${marks.id}', marksToJson(marks));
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
