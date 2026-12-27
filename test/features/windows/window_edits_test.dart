import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist_note.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/edit_hold.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/windows/score_window_host.dart';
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
      expect(saved?['type'], WindowEdit.marks);
      expect((saved!['marks']! as Map)['bookmarks'], edit['bookmarks']);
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

    test('what the main app changed since stays', () async {
      // The window opened on Intro and Coda.
      final main = ScoreMarks.of(book.id)
        ..bookmarks.addAll([mark('Intro', 0), mark('Coda', 3)])
        ..changed();
      final window = windowMarks([mark('Intro', 0), mark('Coda', 3)])
        ..saved = marksToJson(main);
      // Added in the main app meanwhile, as a piece of its own.
      main
        ..bookmarks.insert(1, mark('Solo', 2, ownItem: true))
        ..changed();
      final piece = main.bookmarks[1].item;
      expect(Library.shared.scoreByUid(piece), isNotNull);

      window.bookmarks
        ..removeLast()
        ..first.title = 'Opening'
        ..add(mark('Vamp', 5));
      applyWindowEdit(await crossed(bookmarksEdit(window, book.uid)));
      expect(
        [for (final b in main.bookmarks) (b.title, b.start)],
        [('Opening', 0), ('Solo', 2), ('Vamp', 5)],
      );
      expect(main.bookmarks[1].item, piece);
      expect(Library.shared.scoreByUid(piece), isNotNull);
    });

    test('pages edited in the main app stay as edited', () async {
      final main = ScoreMarks.of(book.id)
        ..bookmarks.addAll([mark('Intro', 0), mark('Coda', 3)])
        ..changed();
      final window = windowMarks([mark('Intro', 0), mark('Coda', 3)])
        ..saved = marksToJson(main);
      // The third page is deleted.
      main.remapPages([0, 1, 3]);
      window.bookmarks.add(mark('New', 1));
      applyWindowEdit(await crossed(bookmarksEdit(window, book.uid)));
      expect(
        [for (final b in main.bookmarks) (b.title, b.start)],
        [('Intro', 0), ('Coda', 2), ('New', 1)],
      );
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

  group('notes', () {
    List<String> texts() => [
      for (final n in ScoreMarks.of(book.id).notes) n.text,
    ];

    test('added in both places, both are kept', () async {
      final main = ScoreMarks.of(book.id)
        ..notes.add(PracticeNote(text: 'Old'))
        ..notesChanged();
      final window = ScoreMarks.empty(book.id)
        ..notes.add(PracticeNote(text: 'Old'))
        ..saved = marksToJson(main);
      main
        ..notes.insert(0, PracticeNote(text: 'From main'))
        ..notesChanged();
      window.notes.insert(0, PracticeNote(text: 'From window'));
      applyWindowEdit(await crossed(notesEdit(window, book.uid)));
      expect(texts(), ['From window', 'From main', 'Old']);
    });

    test('changed in both places, both are kept', () async {
      final main = ScoreMarks.of(book.id)
        ..notes.add(PracticeNote(text: 'Old'))
        ..notesChanged();
      final window = ScoreMarks.empty(book.id)
        ..notes.add(PracticeNote(text: 'Old, slower'))
        ..saved = marksToJson(main);
      main
        ..notes.single.text = 'Old, faster'
        ..notesChanged();
      applyWindowEdit(await crossed(notesEdit(window, book.uid)));
      expect(texts(), ['Old, slower', 'Old, faster']);
    });
  });

  test("a window takes the main app's marks, but keeps its zooms", () {
    final main = ScoreMarks.empty(book.id)
      ..bookmarks.add(mark('Solo', 2))
      ..crops[1] = const Rect.fromLTWH(0.1, 0.1, 0.8, 0.8);
    final window = ScoreMarks.of(book.id);
    final revision = window.revision;
    final j = marksToJson(main);
    window.adoptAll(j);
    expect(window.bookmarks.single.title, 'Solo');
    expect(window.crops.keys, [1]);
    expect(window.revision, greaterThan(revision));
    // The same again changes nothing.
    final after = window.revision;
    window.adoptAll(j);
    expect(window.revision, after);
  });

  group('display', () {
    tearDown(DisplayModes.reset);

    test('modes made in the main app since stay', () async {
      final was = displayEdit();
      DisplayModes.byUid(DisplayModes.portraitUid)!.options.twoUp = true;
      final edit = displayEdit(was: was);

      DisplayModes.reset();
      DisplayModes.add('Rehearsal', DisplayModes.all.last);
      DisplayModes.live.paper = Paper.sepia;
      applyWindowEdit(await crossed(edit));
      expect(DisplayModes.all.first.name, 'Rehearsal');
      expect(DisplayModes.byUid(DisplayModes.portraitUid)!.options.twoUp, true);
      expect(DisplayModes.live.paper, Paper.sepia);
    });

    test('a mode made in a window comes first, one deleted goes', () async {
      final old = DisplayMode(
        uid: 'mode-old',
        when: ModeWhen.manual,
        name: 'Old',
        options: DisplayOptions(),
      );
      DisplayModes.all.insert(0, old);
      final was = displayEdit();
      DisplayModes.remove(old);
      DisplayModes.add('Stage', DisplayModes.all.last);
      final edit = displayEdit(was: was);

      DisplayModes.fromJson((was['modes']! as Map).cast());
      applyWindowEdit(await crossed(edit));
      expect(DisplayModes.all.first.name, 'Stage');
      expect(DisplayModes.byUid(old.uid), isNull);
    });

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

    test("the main app saves a window's setlist notes", () async {
      ScoreWindowLink.listen();
      ScoreWindowLink.start();
      final lib = Library.shared;
      // The samples have no uid of their own.
      final l = lib.saveSetlist(lib.setlists.first.copyWith(uid: 'gig'));
      final own = SetlistNote(id: 1, text: 'Main', place: l.placeAt(1));
      lib.saveSetlist(l.copyWith(stickies: [own]));
      final typed = SetlistNote(id: 2, text: 'Window', place: l.placeAt(0));
      final sent = setlistNotesEdit(l, l.allNotes, [typed, ...l.allNotes]);
      expect(await ScoreWindowLink.send(sent), isTrue);
      expect(lib.setlistById(l.id)!.stickies, unorderedEquals([own, typed]));
      final gone = setlistNotesEdit(l.copyWith(uid: 'gone'), const [], [typed]);
      expect(await ScoreWindowLink.send(gone), isFalse);
    });

    test('an edit made while a sync writes joins what came', () async {
      ScoreWindowLink.listen();
      ScoreWindowLink.start();
      ScoreMarks.of(book.id).notes.clear();
      Map<String, Object?> typed(String text, List<PracticeNote> was) => {
        'type': WindowEdit.notes,
        'uid': book.uid,
        'was': [for (final n in was) n.toJson()],
        'notes': [
          for (final n in was) n.toJson(),
          PracticeNote(text: text).toJson(),
        ],
      };
      final written = Completer<void>();
      final sync = EditHold.run(() async {
        await written.future;
        // Read again with a note that came, as a sync leaves it.
        ScoreMarks.clearCache();
        ScoreMarks.of(book.id).notes
          ..clear()
          ..add(PracticeNote(text: 'Came'));
      });
      var saved = 0;
      final edits = [
        ScoreWindowLink.send(typed('One', const [])),
        ScoreWindowLink.send(typed('Two', [PracticeNote(text: 'One')])),
      ];
      for (final e in edits) {
        e.then((ok) => saved += ok ? 1 : 100).ignore();
      }
      // Longer than a window waits for an answer.
      await Future<void>.delayed(
        ScoreWindowLink.wait + const Duration(milliseconds: 200),
      );
      expect(saved, 0);
      expect(ScoreMarks.of(book.id).notes, isEmpty);
      // Closing now, the window needn't wait: the main app has them.
      await ScoreWindowLink.handOver().timeout(
        const Duration(milliseconds: 500),
      );
      written.complete();
      await sync;
      await UnsavedWork.saveAll();
      expect([
        for (final n in ScoreMarks.of(book.id).notes) n.text,
      ], unorderedEquals(['Came', 'One', 'Two']));
      await Future.wait(edits);
      expect(saved, 2);
    });

    test("a window hears of the main app's own changes", () async {
      ScoreWindowLink.listen();
      // Another window, as the main app knows it.
      final inbox = ReceivePort();
      final heard = <Map<Object?, Object?>>[];
      inbox.listen((m) => heard.add(m as Map));
      addTearDown(inbox.close);
      IsolateNameServer.lookupPortByName(mainPortName)!
          .send({'type': 'hello', 'inbox': inbox.sendPort});
      await pumpEventQueue();
      ScoreMarks.of(book.id)
        ..bookmarks.add(mark('Here', 1))
        ..changed();
      DisplayModes.relay!();
      ScoreMarks.clearCache();
      await pumpEventQueue();
      expect(
        [for (final m in heard) m['type']],
        [WindowEdit.marks, WindowEdit.display, 'reread', WindowEdit.display],
      );
      expect(heard.first['uid'], book.uid);
    });

    test('before the library is replaced the windows close, and it waits '
        'until they have let go', () async {
      ScoreWindowLink.listen();
      final inbox = ReceivePort();
      addTearDown(inbox.close);
      final main = IsolateNameServer.lookupPortByName(mainPortName)!
        ..send({'type': 'hello', 'inbox': inbox.sendPort});
      await pumpEventQueue();
      var closed = false;
      final asked = inbox.first;
      final done = Backups.beforeReplacing!().then((_) => closed = true);
      expect(((await asked) as Map)['type'], 'close');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(closed, isFalse);
      main.send({'type': 'bye', 'inbox': inbox.sendPort});
      await done;
      expect(closed, isTrue);
    });

    testWidgets(
      'a note being typed as its window closes is handed over',
      (tester) => tester.runAsync(() async {
        final marks = ScoreMarks.of(book.id)
          ..notes.add(PracticeNote(text: 'Slow'))
          ..notesChanged();
        // The main app, which takes a moment to answer.
        final heard = <String>[];
        final main = ReceivePort()
          ..listen((m) async {
            if (m case {
              'type': WindowEdit.notes,
              'notes': final List<Object?> n,
            }) {
              await Future<void>.delayed(const Duration(milliseconds: 50));
              heard.add('${(n.single! as Map)['text']}');
              (m['inbox'] as SendPort).send({'seq': m['seq'], 'ok': false});
            } else if (m case {'type': 'bye'}) {
              heard.add('bye');
            }
          });
        addTearDown(main.close);
        IsolateNameServer.removePortNameMapping(mainPortName);
        IsolateNameServer.registerPortWithName(main.sendPort, mainPortName);
        ScoreWindowLink.start();
        marks.notes.single.text = 'Slow here';
        marks.noteTyped();
        addTearDown(() => ScoreWindowHost.released.value = false);
        await ScoreWindowHost.release();
        await pumpEventQueue();
        expect(heard, ['Slow here', 'bye']);
      }),
    );

    test('closing the app, it first takes what is typed in a window', () async {
      ScoreWindowLink.listen();
      ScoreMarks.of(book.id)
        ..notes.clear()
        ..notes.add(PracticeNote(text: 'Slow'))
        ..notesChanged();
      final inbox = ReceivePort();
      addTearDown(inbox.close);
      final main = IsolateNameServer.lookupPortByName(mainPortName)!
        ..send({'type': 'hello', 'inbox': inbox.sendPort});
      inbox.listen((m) async {
        if ((m as Map)['type'] != 'handOver') return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        main
          ..send({
            'type': WindowEdit.notes,
            'uid': book.uid,
            'was': [PracticeNote(text: 'Slow').toJson()],
            'notes': [PracticeNote(text: 'Slow here').toJson()],
            'seq': 1,
            'inbox': inbox.sendPort,
          })
          ..send({'type': 'handed', 'inbox': inbox.sendPort});
      });
      await pumpEventQueue();
      await UnsavedWork.saveAll();
      expect(
        [for (final n in ScoreMarks.of(book.id).notes) n.text],
        ['Slow here'],
      );
    });

    test('closing the app, a window that is gone is soon given up', () async {
      ScoreWindowLink.listen();
      final inbox = ReceivePort();
      IsolateNameServer.lookupPortByName(mainPortName)!
          .send({'type': 'hello', 'inbox': inbox.sendPort});
      inbox.close();
      await pumpEventQueue();
      await UnsavedWork.saveAll().timeout(const Duration(seconds: 3));
    });

    test(
      'asked as the app closes, a window hands over what is typed',
      () async {
        final marks = ScoreMarks.of(book.id)
          ..notes.clear()
          ..notes.add(PracticeNote(text: 'Slow'))
          ..notesChanged();
        final heard = <Object?>[];
        SendPort? window;
        final main = ReceivePort()
          ..listen((m) {
            heard.add((m as Map)['type']);
            window = m['inbox'] as SendPort?;
          });
        addTearDown(main.close);
        IsolateNameServer.removePortNameMapping(mainPortName);
        IsolateNameServer.registerPortWithName(main.sendPort, mainPortName);
        ScoreWindowLink.start();
        await pumpEventQueue();
        final hello = heard.length;
        marks.notes.single.text = 'Slow here';
        marks.noteTyped();
        window!.send({'type': 'handOver'});
        await pumpEventQueue();
        expect(heard.sublist(hello), [WindowEdit.notes, 'handed']);
      },
    );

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
