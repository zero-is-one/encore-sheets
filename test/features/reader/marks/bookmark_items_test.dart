import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/bookmark_items.dart';
import 'package:encore_sheets/features/reader/marks/piece_pages.dart';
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

  test('renaming an item gives a recovered one its bookmark back', () {
    final gone = add('Naima', 1);
    final kept = Library.shared.scoreByUid(add('Old name', 3).item)!;
    final id = Library.shared.scoreByUid(gone.item)!.id;
    marks.bookmarks.remove(gone);
    marks.changed();
    Library.shared.recover(id);
    renameItemBookmark(kept, 'New name');
    expect([
      for (final b in marks.bookmarks) b.title,
    ], unorderedEquals(['New name', 'Naima']));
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

  test('"own item" turned off can be turned on again', () {
    final lib = Library.shared;
    final b = add('Solar', 1);
    final (id, uid) = (lib.scoreByUid(b.item)!.id, b.item);
    setOwnItem(b, on: false);
    marks.changed();
    expect(lib.isTrashed(id), isTrue);

    // The switch says what it will do, and can still be taken back.
    setOwnItem(b, on: true);
    expect(hasOwnItem(b), isTrue);
    setOwnItem(b, on: !hasOwnItem(b));
    marks.changed();
    expect(lib.isTrashed(id), isTrue);

    // Erased meanwhile: a new one.
    lib.eraseFromTrash(id);
    setOwnItem(b, on: true);
    marks.changed();
    expect(liveItemOf(b), isNotNull);
    expect(liveItemOf(b)!.uid, isNot(uid));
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

  InkItem stroke(double x) => InkItem(
    layer: 0,
    kind: InkKind.pen,
    color: const Color(0xFF000000),
    width: 1,
    points: [Offset(x, 0.1), Offset(x, 0.2)],
  );

  test("moving a piece's start keeps its markings on their pages", () {
    final b = add('Piece', 2, 4);
    final ink = ScoreInk.of(Library.shared.scoreByUid(b.item)!.id)
      ..pages.clear()
      ..add(0, stroke(0.1))
      ..add(2, stroke(0.3));
    b.start = 1;
    marks.changed();
    expect(ink.on(0), isEmpty);
    expect(ink.on(1).single.points.first.dx, 0.1);
    expect(ink.on(3).single.points.first.dx, 0.3);
    // Its end moved: they stay, those past it too.
    b.end = 3;
    marks.changed();
    b.end = 4;
    marks.changed();
    expect(ink.on(3).single.points.first.dx, 0.3);
  });

  test("what's on a page a piece loses at its start comes back with it", () {
    final b = add('Piece', 1, 3);
    final ink = ScoreInk.of(Library.shared.scoreByUid(b.item)!.id)
      ..pages.clear()
      ..add(0, stroke(0.1))
      ..add(1, stroke(0.2));
    b.start = 2;
    marks.changed();
    expect(ink.on(0).single.points.first.dx, 0.2);
    expect(ink.on(1), isEmpty);
    b.start = 1;
    marks.changed();
    expect(ink.on(0).single.points.first.dx, 0.1);
    expect(ink.on(1).single.points.first.dx, 0.2);
  });

  test('a piece recovered after its bookmark went gets one again', () {
    final lib = Library.shared;
    final b = add('Naima', 1, 2);
    final id = lib.scoreByUid(b.item)!.id;
    marks.bookmarks.remove(b);
    marks.changed();
    expect(lib.isTrashed(id), isTrue);
    lib.recover(id);
    expect(strayPieces(lib.byId(bookId), marks).single.id, id);
    marks.changed();
    expect(lib.isTrashed(id), isFalse);
    final again = marks.bookmarks.single;
    expect((again.title, again.start, again.end), ('Naima', 1, 2));
    expect(liveItemOf(again)!.id, id);

    // Its bookmark still there, only not a piece any more.
    setOwnItem(again, on: false);
    marks.changed();
    expect(lib.isTrashed(id), isTrue);
    lib.recover(id);
    marks.changed();
    expect(lib.isTrashed(id), isFalse);
    expect(marks.bookmarks.single, same(again));
    expect(hasOwnItem(again), isTrue);

    // And deleting it for real still works.
    marks.bookmarks.clear();
    marks.changed();
    expect(lib.isTrashed(id), isTrue);
  });

  test('a recovered piece is as its bookmark says by then', () {
    final lib = Library.shared;
    final b = add('Naima', 1, 2);
    final id = lib.scoreByUid(b.item)!.id;
    InkItem stroke(double x) => InkItem(
      layer: 0,
      kind: InkKind.pen,
      color: const Color(0xFF000000),
      width: 1,
      points: [Offset(x, 0.1), Offset(x, 0.2)],
    );
    ScoreInk.of(id)
      ..pages.clear()
      ..add(0, stroke(0.1))
      ..add(1, stroke(0.3));
    lib.trashScores([id]);
    b
      ..title = 'Naima (slow)'
      ..start = 2
      ..end = 3;
    marks.changed();
    expect(lib.isTrashed(id), isTrue);

    recoverScore(id);
    final piece = lib.byId(id);
    expect((piece.title, piece.from, piece.to), ('Naima (slow)', 2, 3));
    expect(piece.pages, 2);
    // What's on its page 3 stayed there.
    expect(ScoreInk.of(id).on(0).single.points.first.dx, 0.3);
    expect(piecesBehind(marks), isFalse);

    // Recovered with its book.
    lib.trashScores([bookId, id]);
    recoverScore(bookId);
    expect(lib.byId(id).title, 'Naima (slow)');
    expect(lib.isTrashed(id), isFalse);
  });

  test('a piece bookmarked while its book was in the Trash is made once '
      'the book is recovered', () {
    final lib = Library.shared;
    lib.trashScores([bookId]);
    final b = add('Naima', 1, 2);
    expect(b.item, isEmpty);
    recoverScore(bookId);
    final piece = liveItemOf(b)!;
    expect((piece.title, piece.from, piece.to), ('Naima', 1, 2));
  });

  test('where the pages of a range went', () {
    ({int start, int end})? moved(List<int?> order) => movedRange(2, 4, order);
    expect(moved([0, 1, 2, 3, 4, 5]), (start: 2, end: 4));
    expect(moved([0, 1, 4, 3, 2, 5]), (start: 2, end: 4), reason: 'reversed');
    expect(moved([0, 1, 3, 4, 5]), (start: 2, end: 3), reason: 'first gone');
    expect(moved([0, 1, 2, null, null, null, null, 3, 4]), (start: 2, end: 8));
    expect(moved([0, 1, 2, 5, 3, 4]), (start: 2, end: 5), reason: 'one in it');
    expect(moved([0, 1, 2, 3, 5, 6, 7, 8, 4]), (
      start: 2,
      end: 3,
    ), reason: 'one taken far away');
    expect(moved([0, 1, 2, 2, 3, 4]), (start: 2, end: 5), reason: 'a copy');
    expect(moved([0, 1, 5]), isNull);
    for (final (order, end) in const [
      ([2, null, 3, 4, 2], 3),
      ([2, null, 3, 2, 4], 4),
      ([2, 2, null, 3, null, 4], 5),
      ([2, 3, null, 2, 4], 4),
    ]) {
      expect(moved(order), (start: 0, end: end), reason: 'inserted: $order');
    }
    for (final (order, start) in const [
      ([3, 0, 1, 2, 3, 4], 3),
      ([4, 0, 1, 5, 6, 2, 3, 4], 5),
      ([2, 3, 4, 0, 2, 3, 4], 0),
      ([2, 3, 4, 4, 2], 0),
      // With pages inserted between.
      ([0, 1, 3, null, null, 2, 3, 4, 5], 5),
      ([2, null, 2, 3, 4], 2),
    ]) {
      expect(moved(order), (
        start: start,
        end: start + 2,
      ), reason: 'a copy moved away: $order');
    }
  });

  test('copies of its pages apart from a piece never move it', () {
    // Every way to copy up to three of its pages, but for all in order: that
    // is as good as the piece itself.
    final copies = <List<int>>[
      for (final a in [2, 3, 4]) ...[
        [a],
        for (final b in [2, 3, 4]) ...[
          [a, b],
          for (final c in [2, 3, 4])
            if ((a, b, c) != (2, 3, 4)) [a, b, c],
        ],
      ],
    ];
    const runs = [
      [2, 3, 4],
      [2, null, 3, 4],
      [2, 3, null, null, 4],
      [2, null, 3, null, 4],
      [2, 2, 3, 4],
      [2, 3, 3, null, 4],
      [2, 5, 3, 4],
    ];
    for (final run in runs) {
      for (final copy in copies) {
        for (final between in const [
          [null],
          [null, null],
          [0],
          [0, null],
        ]) {
          final front = [1, ...copy, ...between];
          expect(movedRange(2, 4, [...front, ...run, 6]), (
            start: front.length,
            end: front.length + run.length - 1,
          ), reason: '$copy, $between before $run');
          expect(movedRange(2, 4, [1, ...run, ...between, ...copy, 6]), (
            start: 1,
            end: run.length,
          ), reason: '$copy, $between after $run');
        }
        if (run.contains(5)) continue;
        // Right before it they may belong to it: nothing of it is cut off.
        final at = movedRange(2, 4, [1, ...copy, ...run, 6])!;
        expect(at.start, lessThanOrEqualTo(1 + copy.length), reason: '$copy');
        expect(
          at.end,
          copy.length + run.length,
          reason: '$copy right before $run',
        );
      }
    }
    // Among its pages.
    for (final order in const [
      [2, 4, 3, 4],
      [2, null, 4, null, 3, 4],
      [2, 4, 3, null, 4],
    ]) {
      expect(movedRange(2, 4, order), (start: 0, end: order.length - 1));
    }
  });

  test('a copy of a page moved to the front leaves the piece whole', () {
    final b = add('Song', 4, 5);
    marks.remapPages([4, 0, 1, 2, 3, 4, 5]);
    final piece = Library.shared.scoreByUid(b.item)!;
    expect((piece.from, piece.to), (5, 6));
  });
}
