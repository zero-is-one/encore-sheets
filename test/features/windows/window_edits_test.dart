import 'dart:isolate';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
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
    tearDown(DisplayModes.reset);

    test('a window’s modes and paper are saved', () async {
      // As the window's Display card and Settings leave them.
      DisplayModes.live.paper = Paper.sepia;
      DisplayModes.byUid(DisplayModes.portraitUid)!.options.twoUp = true;
      DisplayModes.pin(DisplayModes.byUid(DisplayModes.landscapeUid));
      final edit = displayEdit();

      // The main app, before: nothing of the sort.
      DisplayModes.reset();
      final before = DisplayModes.changed.value;

      final saved = applyWindowEdit(await crossed(edit));
      expect(saved, isNotNull);
      expect(DisplayModes.live.paper, Paper.sepia);
      expect(DisplayModes.byUid(DisplayModes.portraitUid)!.options.twoUp, true);
      expect(DisplayModes.pinned, DisplayModes.landscapeUid);
      // Open readers are told.
      expect(DisplayModes.changed.value, greaterThan(before));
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
      expect(DisplayModes.relay, isNotNull);
      ScoreWindowLink.stop();
      expect(ScoreMarks.relay, isNull);
      expect(DisplayModes.relay, isNull);
    });
  });
}
