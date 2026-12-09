import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/marks/bookmark_import.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('outline', () {
    test('each entry runs to the next one, the last to the end', () {
      final b = bookmarksFromOutline([
        (title: 'Misty', page: 9),
        (title: 'Autumn Leaves', page: 2),
        (title: 'Intro', page: 2),
        (title: 'Off the end', page: 40),
      ], 12);
      expect(
        [for (final x in b) (x.title, x.start, x.end)],
        [('Autumn Leaves', 2, null), ('Intro', 2, 8), ('Misty', 9, 11)],
      );
    });
  });

  group('songbook index', () {
    test('reads named columns in any order', () {
      final rows = parseSongbookIndex(
        'Pages,Title,Composer,Key,Tags,Labels\n'
        '42-43,Autumn Leaves,Kosma,Gm,standard|ballad,gig|standard\n'
        '"57",Blue Bossa,Dorham,Cm,,\n',
        200,
      );
      expect(rows.length, 2);
      expect(rows[0].title, 'Autumn Leaves');
      expect((rows[0].start, rows[0].end), (41, 42));
      expect(rows[0].composer, 'Kosma');
      expect(rows[0].key, 'Gm');
      expect(rows[0].tags, ['standard', 'ballad', 'gig']);
      expect((rows[1].start, rows[1].end), (56, 56));
    });

    test('without a header: title, pages, composer', () {
      final rows = parseSongbookIndex(
        'Misty;180–181;Garner\n"Take Five; live";9;Desmond\n',
        200,
      );
      expect(rows.map((r) => r.title), ['Misty', 'Take Five; live']);
      expect((rows[0].start, rows[0].end), (179, 180));
      expect(rows[1].composer, 'Desmond');
    });

    test('tabs, an end column, and rows outside the book', () {
      final rows = parseSongbookIndex(
        'title\tstart\tend\nA\t3\t5\nB\t99\t\n\t4\t\nC\tx\t\n',
        10,
      );
      expect([for (final r in rows) (r.title, r.start, r.end)], [
        ('A', 2, 4),
      ]);
    });

    test('rows become items with their details', () {
      Library.shared = Library.sample();
      ScoreMarks.clearCache();
      final book = Library.shared.scores.first;
      final marks = ScoreMarks.of(book.id)..bookmarks.clear();
      final n = addSongbookItems(
        marks,
        parseSongbookIndex('title,pages,composer\nMisty,2-3,Garner\n', 10),
      );
      expect(n, 1);
      final item = Library.shared.scoreByUid(marks.bookmarks.single.item)!;
      expect((item.title, item.composer, item.from, item.to), (
        'Misty',
        'Garner',
        1,
        2,
      ));
    });
  });
}
