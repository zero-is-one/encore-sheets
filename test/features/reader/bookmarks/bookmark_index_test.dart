import 'package:encore_sheets/features/reader/bookmarks/bookmark_index.dart';
import 'package:encore_sheets/features/reader/bookmarks/bookmark_row.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Bookmark _b(String title, int start, [int? end]) => Bookmark(
  title: title,
  start: start,
  end: end,
  color: const Color(0xFF000000),
);

/// Titles and headings of [entries], as short strings.
List<String> _show(List<BookmarkEntry> entries) => [
  for (final e in entries)
    switch (e) {
      RecentHeading() => 'RECENT',
      LetterHeading(:final letter) => '[$letter]',
      GoToPageEntry(:final page) => 'go ${page + 1}',
      BookmarkRowEntry(:final bookmark) => bookmark.title,
    },
];

void main() {
  final shenandoah = _b('Shenandoah', 40, 41);
  final amazing = _b('Amazing Grace', 2);
  final danny = _b('Danny Boy', 12, 13);
  final elise = _b('Für Elise', 20);
  final all = [shenandoah, amazing, danny, elise];
  const composers = {'Danny Boy': 'Weatherly', 'Für Elise': 'Beethoven'};
  String composerOf(Bookmark b) => composers[b.title] ?? '';

  List<String> list({
    String query = '',
    BookmarkSort sort = BookmarkSort.page,
    List<Bookmark> bookmarks = const [],
    List<Bookmark> recent = const [],
  }) => _show(
    bookmarkEntries(
      bookmarks: bookmarks.isEmpty ? all : bookmarks,
      query: query,
      sort: sort,
      recent: recent,
      pageCount: 60,
      composerOf: composerOf,
    ),
  );

  test('sorts by page unless told otherwise', () {
    expect(BookmarkBrowse.of(-1).sort, BookmarkSort.page);
    expect(list(), ['Amazing Grace', 'Danny Boy', 'Für Elise', 'Shenandoah']);
  });

  test('by title, under index letters', () {
    expect(list(sort: BookmarkSort.title), [
      '[A]', 'Amazing Grace', '[D]', 'Danny Boy', //
      '[F]', 'Für Elise', '[S]', 'Shenandoah',
    ]);
  });

  test('recent: only the bookmarks opened, newest first', () {
    expect(list(sort: BookmarkSort.recent, recent: [elise, amazing]), [
      'Für Elise',
      'Amazing Grace',
    ]);
  });

  test('a long list leads with the last three opened', () {
    final many = [for (var i = 0; i < 10; i++) _b('Song $i', i)];
    final shown = list(
      bookmarks: many,
      recent: [many[7], many[2], many[5], many[1]],
    );
    expect(shown.take(5), ['RECENT', 'Song 7', 'Song 2', 'Song 5', 'Song 0']);
    // A short one doesn't.
    expect(list(recent: [elise]).first, 'Amazing Grace');
  });

  test('search: titles and composers, every word, any case or accent', () {
    expect(list(query: 'fur'), ['Für Elise']);
    expect(list(query: 'BEETHOVEN'), ['Für Elise']);
    expect(list(query: 'boy weather'), ['Danny Boy']);
    expect(list(query: 'zzz'), isEmpty);
  });

  test('search: titles starting with it come first, then by page', () {
    final b = [
      _b('Old Grace', 1),
      _b('Grace Notes', 9),
      _b('Amazing Grace', 3),
    ];
    expect(list(bookmarks: b, query: 'grace'), [
      'Grace Notes',
      'Old Grace',
      'Amazing Grace',
    ]);
  });

  test('a page number offers to go there, if the book has it', () {
    expect(list(query: '12'), ['go 12']);
    expect(list(query: '61'), isEmpty);
    expect(list(query: '0'), isEmpty);
    expect(pageQuery(' 7 ', 10), 6);
  });

  test('the open page is in the bookmark covering fewest pages', () {
    final wide = _b('Movement', 0, 9);
    final run = _b('Tricky run', 4);
    expect(bookmarkAt([wide, run], 4), run);
    expect(bookmarkAt([wide, run], 5), wide);
    expect(bookmarkAt([wide, run], 10), isNull);
  });

  test('opening one moves it to the front of recent', () {
    final browse = BookmarkBrowse.of(-2)
      ..opened(amazing)
      ..opened(danny)
      ..opened(amazing);
    expect(browse.recent(all), [amazing, danny]);
    expect(browse.recent([danny]), [danny]);
  });

  test('lights the search words in a title', () {
    const style = TextStyle();
    final spans = litSpans('Amazing Grace', 'grace', style);
    expect([for (final s in spans) s.text], ['Amazing ', 'Grace']);
    expect(spans.last.style?.color, isNot(style.color));
    expect(litSpans('Hi', '', style).single.text, 'Hi');
  });
}
