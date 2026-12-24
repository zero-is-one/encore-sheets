import 'package:encore_sheets/features/reader/marks/songbook_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// The guess for [text]: whether it has headings, and each column.
  List<Object> guess(String text) {
    final g = SongbookSheet.parse(text).guess();
    return [g.headings, ...g.fields];
  }

  const title = IndexField.title;
  const start = IndexField.start;
  const end = IndexField.end;
  const pages = IndexField.pages;
  const composer = IndexField.composer;
  const skip = IndexField.skip;

  test('reads the line ends of any system', () {
    for (final end in ['\n', '\r\n', '\r']) {
      expect(SongbookSheet.parse('Title,Page${end}Misty,3$end').rows, [
        ['Title', 'Page'],
        ['Misty', '3'],
      ]);
    }
  });

  test('a line break inside a quoted cell leaves the row whole', () {
    expect(
      SongbookSheet.parse(
        '"Page\r\nno.";Title\r\n3;"Blue\r\n""Monk"" 2"\r\n5;Nardis\r\n',
      ).rows,
      [
        ['Page no.', 'Title'],
        ['3', 'Blue "Monk" 2'],
        ['5', 'Nardis'],
      ],
    );
  });

  test('a stray quote takes only its own line', () {
    // Never closed, and closed by the quote that opens another row.
    expect(SongbookSheet.parse('Title,Page\n"Heroes,3\nMisty,5').rows, [
      ['Title', 'Page'],
      ['Heroes,3'],
      ['Misty', '5'],
    ]);
    expect(SongbookSheet.parse('"Heroes,3\n"Misty, slow",5\nNardis,6').rows, [
      ['Heroes,3'],
      ['Misty, slow', '5'],
      ['Nardis', '6'],
    ]);
  });

  group('guessing', () {
    test('common page headings, however they are written', () {
      for (final (first, last) in [
        ('Start Page', 'End Page'),
        ('start_page', 'end_page'),
        ('First page', 'Last page'),
        ('Page no.', 'To'),
        ('Page', 'End'),
      ]) {
        expect(guess('Title,$first,$last\nMisty,3,4\n'), [
          true,
          title,
          start,
          end,
        ], reason: first);
      }
    });

    test('a column with ranges in it is pages', () {
      expect(guess('Title,Page\nMisty,3\nTenderly,4-5\n'), [
        true,
        title,
        pages,
      ]);
    });

    test('no headings: title, start, end', () {
      expect(guess('Misty,3,4\nTenderly,5,\nNardis,6,9\n'), [
        false,
        title,
        start,
        end,
      ]);
      expect(guess('Misty,3,4,Garner\nNardis,6,9,Davis\n'), [
        false,
        title,
        start,
        end,
        composer,
      ]);
    });

    test('no headings: numbers that come before the start are no end', () {
      expect(guess('Misty,30,4\nNardis,60,9\n'), isNot(contains(end)));
    });

    test('no headings: the pages first, or last', () {
      expect(guess('3,Misty\n5,Nardis\n'), [false, start, title]);
      expect(guess('Misty,Garner,3\nNardis,Davis,5\n'), [
        false,
        title,
        composer,
        start,
      ]);
    });

    test('headings we don’t know, by what is under them', () {
      expect(guess('Lied,Von,Bis\nMisty,3,4\nNardis,5,6\n'), [
        true,
        title,
        start,
        end,
      ]);
    });

    test('a piece called Start is not a heading', () {
      expect(guess('Start,3,Smith\nTune,4,Jones\n'), [
        false,
        title,
        start,
        composer,
      ]);
    });

    test('columns we don’t know are skipped beside a Title', () {
      expect(guess('Title,Page,Notes\nMisty,3,slow\n'), [
        true,
        title,
        start,
        skip,
      ]);
    });

    test('an empty file', () {
      expect(guess('\n \n'), [false]);
    });
  });

  group('changing a column', () {
    final layout = SongbookSheet.parse('Misty,3,4\n').guess();

    test('takes the field from the column that had it', () {
      expect(layout.withField(2, title).fields, [skip, start, title]);
    });

    test('start and pages replace each other', () {
      expect(layout.withField(2, pages).fields, [title, skip, pages]);
    });

    test('any number can be skipped', () {
      expect(layout.withField(1, skip).withField(2, skip).fields, [
        title,
        skip,
        skip,
      ]);
    });
  });

  List<SheetRow> read(String text, {int shift = 0}) {
    final s = SongbookSheet.parse(text);
    return s.read(s.guess(), pageCount: 20, shift: shift);
  }

  test('the shift moves start, end and ranges', () {
    final rows = read('Title,Page,End\nMisty,1,2\nNardis,3-5,\n', shift: 12);
    expect(
      [for (final r in rows) (r.entry!.start, r.entry!.end)],
      [(12, 13), (14, 16)],
    );
    expect(shiftPages('3-5', 12), '15–17');
    expect(shiftPages('p. 3', -1), 'p. 2');
  });

  test('rows that can’t be imported say why', () {
    const text = 'Title,Start,End\n,4,\nA,,\nB,x,\nC,2,\nD,19,\nE,21,\n';
    List<IndexProblem?> problems(int shift) => [
      for (final r in read(text, shift: shift)) r.problem,
    ];
    expect(problems(0), [
      IndexProblem.noTitle,
      IndexProblem.noPage,
      IndexProblem.noPage,
      null,
      null,
      IndexProblem.pastLast,
    ]);
    expect(problems(-2)[3], IndexProblem.beforeFirst);
    expect(problems(-2)[5], isNull);
    expect(problems(2)[4], IndexProblem.pastLast);
    for (final r in read(text)) {
      expect(r.entry == null, r.problem != null);
    }
  });

  test('no end page runs up to the next piece, in page order', () {
    List<(int, int)> pages(String text, {int shift = 0}) => [
      for (final r in read(text, shift: shift))
        if (r.entry case final e?) (e.start + 1, e.end + 1),
    ];
    // Out of order, two on one page, and the last to the end of the book.
    expect(pages('Title,Page\nC,9\nA,3\nB,5\nB2,5\n'), [
      (9, 20),
      (3, 4),
      (5, 5),
      (5, 8),
    ]);
    expect(pages('Title,Page\nA,3\nB,5\n', shift: 2), [(5, 6), (7, 20)]);
    // Given ends stay, and a row with no title still ends the one before.
    expect(pages('Title,Start,End\nA,3,4\nB,6,\n,9,\nC,12,12\n'), [
      (3, 4),
      (6, 8),
      (12, 12),
    ]);
  });

  test('a wrong end page is noted and kept inside', () {
    final rows = read('Title,Start,End\nA,4,4\nB,9,7\nC,18,25\nD,10,12\n');
    expect(
      [for (final r in rows) (r.entry!.start, r.entry!.end, r.note)],
      [
        (3, 3, null),
        (8, 8, IndexNote.endBeforeStart),
        (17, 19, IndexNote.endPastLast),
        (9, 11, null),
      ],
    );
  });

  test('empty columns are left out of the table', () {
    expect(SongbookSheet.parse('Title,,Page,,\nMisty,,3,,\n').columns, [0, 2]);
  });
}
