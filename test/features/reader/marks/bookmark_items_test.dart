import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/bookmark_items.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int bookId;
  late ScoreMarks marks;

  setUp(() {
    Library.shared = Library.sample();
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    bookId = Library.shared.scores.first.id;
    marks = ScoreMarks.of(bookId)..bookmarks.clear();
  });

  Bookmark add(String title, int start, [int? end]) {
    final b = Bookmark(
      title: title,
      start: start,
      end: end,
      color: const Color(0xFFF59E0B),
      ownItem: true,
    );
    marks.bookmarks.add(b);
    marks.changed();
    return b;
  }

  test('turning on "own item" adds an item for the range', () {
    final b = add('Autumn Leaves', 4, 5);
    final item = Library.shared.scoreByUid(b.item)!;
    expect(item.title, 'Autumn Leaves');
    expect((item.from, item.to, item.pages), (4, 5, 2));
    expect(item.parent, Library.shared.byId(bookId).uid);
  });

  test('the item follows its bookmark, and goes with it', () {
    final b = add('Misty', 2);
    final id = Library.shared.scoreByUid(b.item)!.id;
    b
      ..title = 'Misty (ballad)'
      ..end = 3;
    marks.changed();
    final item = Library.shared.byId(id);
    expect((item.title, item.from, item.to), ('Misty (ballad)', 2, 3));

    b.ownItem = false;
    marks.changed();
    expect(Library.shared.isTrashed(id), isTrue);
  });

  test('deleting the bookmark trashes its item', () {
    final b = add('Blue Bossa', 1);
    final id = Library.shared.scoreByUid(b.item)!.id;
    marks.bookmarks.remove(b);
    marks.changed();
    expect(Library.shared.isTrashed(id), isTrue);
  });

  test('a new item starts with the ink on its pages', () {
    final ink = ScoreInk.of(bookId);
    ink.pages
      ..[1] = ink.on(0)
      ..[4] = [...ink.on(0)];
    final b = add('Piece', 4, 5);
    final item = Library.shared.scoreByUid(b.item)!;
    final itemInk = ScoreInk.of(item.id);
    expect(itemInk.pages.keys, everyElement(lessThan(2)));
    expect(itemInk.on(0).length, ink.on(4).length);
  });

  test('renaming the item renames its bookmark', () {
    final b = add('Old name', 0);
    final item = Library.shared.scoreByUid(b.item)!;
    renameItemBookmark(item, 'New name');
    expect(b.title, 'New name');
  });

  test("bookmarks inside an item don't make items", () {
    final b = add('Piece', 0, 1);
    final item = Library.shared.scoreByUid(b.item)!;
    final inner = ScoreMarks.of(item.id)
      ..bookmarks.add(
        Bookmark(
          title: 'Bridge',
          start: 1,
          color: const Color(0xFFF59E0B),
          ownItem: true,
        ),
      );
    final count = Library.shared.scores.length;
    inner.changed();
    expect(Library.shared.scores.length, count);
  });

  test('an item the user deleted stays deleted', () {
    final b = add('Solar', 1);
    final lib = Library.shared;
    final id = lib.scoreByUid(b.item)!.id;
    final count = lib.scores.length;
    lib.trashScores([id]);
    marks.changed();
    expect(lib.scores.length, count - 1);
    expect(hasOwnItem(b), isFalse);

    // Restored, it's the bookmark's again.
    lib.recover(id);
    marks.changed();
    expect(lib.isTrashed(id), isFalse);
    expect(hasOwnItem(b), isTrue);

    // Turned on again after deleting it: a new one.
    lib.trashScores([id]);
    setOwnItem(b, on: true);
    marks.changed();
    expect(liveItemOf(b)!.id, isNot(id));
  });

  test('undoing a deleted bookmark brings its item back', () {
    final b = add('Nardis', 1);
    final id = Library.shared.scoreByUid(b.item)!.id;
    marks.bookmarks.remove(b);
    marks.changed();
    marks.bookmarks.add(b);
    marks.changed();
    expect(Library.shared.isTrashed(id), isFalse);
    expect(liveItemOf(b)!.id, id);
  });
}
