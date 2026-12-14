import 'dart:isolate';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_display.dart';
import 'package:encore_sheets/features/windows/score_window_link.dart';
import 'package:encore_sheets/features/windows/window_edits.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// [message] as another isolate receives it: sent through a port.
Future<Map<Object?, Object?>> crossed(Map<String, Object?> message) async {
  final port = ReceivePort();
  port.sendPort.send(message);
  final got = await port.first;
  return got as Map<Object?, Object?>;
}

void main() {
  late Score book;

  setUp(() {
    Library.shared = Library.sample();
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    ScoreDisplays.byScore.clear();
    book = Library.shared.scores.first;
    ScoreMarks.of(book.id).bookmarks.clear();
  });

  Bookmark mark(String title, int start, {bool ownItem = false}) => Bookmark(
    title: title,
    start: start,
    color: const Color(0xFF38BDF8),
    ownItem: ownItem,
  );

  /// The bookmarks as a score window holds them: a copy of its own.
  ScoreMarks windowMarks(List<Bookmark> list) =>
      ScoreMarks.empty(book.id)..bookmarks.addAll(list);

  group('bookmarks', () {
    test('a window’s edit is saved as the score’s bookmarks', () async {
      final edit = bookmarksEdit(
        windowMarks([mark('Intro', 0), mark('Coda', 3)]),
        book.uid,
      );
      expect(edit['type'], WindowEdit.bookmarks);
      expect(edit['uid'], book.uid);

      final saved = applyWindowEdit(await crossed(edit));
      final marks = ScoreMarks.of(book.id);
      expect([for (final b in marks.bookmarks) b.title], ['Intro', 'Coda']);
      expect(marks.bookmarks[1].start, 3);
      expect(saved?['bookmarks'], edit['bookmarks']);
    });

    test('the main app makes the items, and the window takes them', () async {
      final window = windowMarks([mark('Misty', 2, ownItem: true)]);
      final shown = window.bookmarks.single;
      final saved = applyWindowEdit(
        await crossed(bookmarksEdit(window, book.uid)),
      )!;
      final item = ScoreMarks.of(book.id).bookmarks.single.item;
      expect(Library.shared.scoreByUid(item)?.title, 'Misty');

      adoptWindowEdit(await crossed(saved));
      // The window's own copy now has the item, on the same bookmark.
      expect(ScoreMarks.of(book.id).bookmarks.single.item, item);
      window.adoptBookmarks(ScoreMarks.of(book.id).bookmarks);
      expect(window.bookmarks.single, same(shown));
      expect(shown.item, item);
    });

    test('a songbook index gives its items their details', () async {
      final window = windowMarks([mark('Autumn Leaves', 4, ownItem: true)]);
      final edit = bookmarksEdit(
        window,
        book.uid,
        songbook: {
          0: (
            title: 'Autumn Leaves',
            start: 4,
            end: 5,
            composer: 'Kosma',
            genre: 'Jazz',
            key: 'G minor',
            tags: ['standard'],
          ),
        },
      );
      applyWindowEdit(await crossed(edit));
      final item = Library.shared.scoreByUid(
        ScoreMarks.of(book.id).bookmarks.single.item,
      )!;
      expect(item.composer, 'Kosma');
      expect(item.keySignature, 'G minor');
      expect(item.tags, contains('standard'));
    });

    test('an unknown score is not saved', () async {
      final edit = bookmarksEdit(windowMarks([mark('X', 0)]), 'no-such-uid');
      expect(applyWindowEdit(await crossed(edit)), isNull);
    });

    test('merging keeps the bookmarks open on screen', () {
      final a = mark('A', 0);
      final list = [a, mark('B', 1)];
      mergeBookmarks(list, [mark('A2', 0)]);
      expect(list, [same(a)]);
      expect(a.title, 'A2');
      mergeBookmarks(list, [mark('A3', 0), mark('C', 2)]);
      expect(list.first, same(a));
      expect([for (final b in list) b.title], ['A3', 'C']);
    });
  });

  group('display', () {
    test('a score’s own options and the defaults are saved', () async {
      final defaults = DisplayOptions.shared;
      // As the window's Display card leaves them.
      final own = ScoreDisplays.start(book.id, defaults)
        ..values.paper = Paper.sepia;
      own.changed(defaults);
      defaults.fit = FitMode.page;
      final edit = displayEdit(book.id, book.uid);

      // The main app, before: nothing of the sort.
      ScoreDisplays.byScore.clear();
      defaults.fit = FitMode.width;
      final before = ScoreDisplays.received.value;

      final saved = applyWindowEdit(await crossed(edit));
      expect(saved, isNotNull);
      expect(ScoreDisplays.of(book.id).paper, Paper.sepia);
      expect(identical(DisplayOptions.shared, defaults), isTrue);
      expect(defaults.fit, FitMode.page);
      // Open readers are told.
      expect(ScoreDisplays.received.value, greaterThan(before));
    });

    test('back on the defaults drops the score’s own', () async {
      ScoreDisplays.start(book.id, DisplayOptions.shared)
        ..values.paper = Paper.night
        ..changed(DisplayOptions());
      final edit = {...displayEdit(book.id, book.uid), 'own': null};
      applyWindowEdit(await crossed(edit));
      expect(ScoreDisplays.byScore[book.id], isNull);
    });
  });

  group('link', () {
    tearDown(() {
      ScoreWindowLink.stop();
      ScoreWindowLink.close();
    });

    test('with no main app, an edit is not saved', () async {
      ScoreWindowLink.start();
      final ok = await ScoreWindowLink.send(
        bookmarksEdit(windowMarks([mark('Lost', 0)]), book.uid),
      );
      expect(ok, isFalse);
    });

    test('the main app saves a window’s edit and answers', () async {
      ScoreWindowLink.listen();
      ScoreWindowLink.start();
      final ok = await ScoreWindowLink.send(
        bookmarksEdit(windowMarks([mark('Kept', 1)]), book.uid),
      );
      expect(ok, isTrue);
      expect(ScoreMarks.of(book.id).bookmarks.single.title, 'Kept');
    });

    test('a window hands bookmark edits over by itself', () async {
      ScoreWindowLink.listen();
      ScoreWindowLink.start();
      expect(ScoreMarks.relay, isNotNull);
      expect(ScoreDisplays.relay, isNotNull);
      ScoreWindowLink.stop();
      expect(ScoreMarks.relay, isNull);
    });
  });
}
