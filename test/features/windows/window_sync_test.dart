import 'dart:isolate';
import 'dart:ui' show Color, IsolateNameServer;

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/edit_hold.dart';
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/windows/score_window_link.dart';
import 'package:encore_sheets/features/windows/window_edits.dart';
import 'package:flutter_test/flutter_test.dart';

/// A score window's edits when a sync changes the score meanwhile.
void main() {
  late Score book;

  setUp(() {
    Library.shared = Library.sample();
    ScoreMarks.clearCache();
    book = Library.shared.scores.first;
  });
  tearDown(ScoreWindowLink.close);

  /// Sends [edit] while a sync deletes the first page of [book], which has
  /// the marks [came] then. [late]: it arrives when they are written.
  Future<void> heldOver(
    Map<String, Object?> edit,
    void Function(ScoreMarks marks) came, {
    bool late = false,
  }) async {
    ScoreWindowLink.listen();
    final inbox = ReceivePort();
    addTearDown(inbox.close);
    final main = IsolateNameServer.lookupPortByName(mainPortName)!
      ..send({'type': 'hello', 'inbox': inbox.sendPort});
    await pumpEventQueue();
    await EditHold.run(() async {
      main.send({...edit, 'uid': book.uid, 'seq': 1, 'inbox': inbox.sendPort});
      if (!late) await pumpEventQueue();
      ScoreMarks.clearCache(
        moved: {
          book.id: [1, 2, 3],
        },
      );
      came(ScoreMarks.of(book.id));
    });
    await pumpEventQueue();
  }

  for (final (what, meanwhile, saved) in <(String, void Function(), bool)>[
    (
      'a sync gives its score another uid',
      () => Library.shared.renameScoreUid(book.uid, 'theirs'),
      true,
    ),
    ('another library comes', () => Library.shared = Library.sample(), false),
  ]) {
    test('a note of a window that closes before $what is '
        '${saved ? 'saved' : 'not put in it'}', () async {
      ScoreWindowLink.listen();
      ScoreMarks.of(book.id).notes.clear();
      final inbox = ReceivePort();
      addTearDown(inbox.close);
      final main = IsolateNameServer.lookupPortByName(mainPortName)!;
      await EditHold.run(() async {
        main
          ..send({
            'type': WindowEdit.notes,
            'uid': book.uid,
            'seq': 1,
            'inbox': inbox.sendPort,
            'was': <Object?>[],
            'notes': [PracticeNote(text: 'Held').toJson()],
          })
          ..send({'type': 'bye', 'inbox': inbox.sendPort});
        await pumpEventQueue();
        meanwhile();
      });
      await pumpEventQueue();
      expect(
        [for (final n in ScoreMarks.of(book.id).notes) n.text],
        [if (saved) 'Held'],
      );
    });
  }

  for (final late in [false, true]) {
    final which = late ? 'arriving' : 'held';
    test('$which notes go to the pages theirs are now', () async {
      Map<String, Object?> note(String text, int? page) =>
          PracticeNote(text: text, page: page).toJson();
      await heldOver(
        {
          'type': WindowEdit.notes,
          'was': [note('Gone', 0), note('Slow', 0), note('Soft', 2)],
          'notes': [
            note('Gone', 0),
            note('Slower', 0),
            note('Softer', 2),
            note('New', 3),
          ],
        },
        (marks) => marks.notes
          ..clear()
          ..add(PracticeNote(text: 'Soft', page: 1)),
        late: late,
      );
      expect([
        for (final n in ScoreMarks.of(book.id).notes) (n.text, n.page),
      ], unorderedEquals([('Slower', null), ('Softer', 1), ('New', 2)]));
    });

    test('$which bookmarks go to the pages theirs are now', () async {
      Map<String, Object?> mark(String title, int start, [int? end]) => {
        'title': title,
        'start': start,
        'end': end,
      };
      await heldOver(
        {
          'type': WindowEdit.bookmarks,
          'was': [mark('Gone', 0), mark('Coda', 2)],
          'bookmarks': [
            mark('Went', 0),
            mark('End', 2),
            mark('Part', 0, 1),
            {...mark('Misty', 3, 3), 'ownItem': true},
          ],
          'songbook': [
            {'index': 3, 'title': 'Misty', 'composer': 'Garner'},
          ],
        },
        (marks) => marks.bookmarks
          ..clear()
          ..add(
            Bookmark(title: 'Coda', start: 1, color: const Color(0xFFF59E0B)),
          ),
        late: late,
      );
      final marks = ScoreMarks.of(book.id).bookmarks;
      expect([
        for (final b in marks) (b.title, b.start, b.end),
      ], unorderedEquals([('End', 1, null), ('Part', 0, 0), ('Misty', 2, 2)]));
      final item = marks.firstWhere((b) => b.title == 'Misty').item;
      expect(Library.shared.scoreByUid(item)?.composer, 'Garner');
    });
  }

  test('an edit made after a window follows the pages stays there', () async {
    ScoreWindowLink.listen();
    ScoreMarks.of(book.id).notes.clear();
    final inbox = ReceivePort();
    final heard = <Map<Object?, Object?>>[];
    inbox.listen((m) => heard.add(m as Map));
    addTearDown(inbox.close);
    final main = IsolateNameServer.lookupPortByName(mainPortName)!;
    void send(String type, [Map<String, Object?> more = const {}]) =>
        main.send({'type': type, 'inbox': inbox.sendPort, ...more});
    void type(int seq, List<PracticeNote> was, List<PracticeNote> now) =>
        send(WindowEdit.notes, {
          'uid': book.uid,
          'seq': seq,
          'was': [for (final n in was) n.toJson()],
          'notes': [for (final n in now) n.toJson()],
        });
    send('hello');
    await pumpEventQueue();
    await EditHold.run(() async {
      // Not answered with what's half written.
      send('ask', {'uid': book.uid});
      await pumpEventQueue();
      expect(heard, isEmpty);
      for (var i = 0; i < 2; i++) {
        ScoreMarks.clearCache(
          moved: {
            book.id: [1, 2, 3],
          },
        );
      }
      ScoreMarks.of(book.id).notes.clear();
    });
    final note = PracticeNote(text: 'One', page: 3);
    // Before either is followed, between them, and after.
    type(1, [], [note]);
    send('followed');
    type(
      2,
      [PracticeNote(text: 'One', page: 2)],
      [PracticeNote(text: 'One', page: 2), PracticeNote(text: 'Two', page: 2)],
    );
    send('followed');
    type(3, [], [PracticeNote(text: 'Three', page: 1)]);
    await pumpEventQueue();
    expect([
      for (final n in ScoreMarks.of(book.id).notes) (n.text, n.page),
    ], unorderedEquals([('One', 1), ('Two', 1), ('Three', 1)]));
    expect([
      for (final m in heard) m['type'],
    ], containsAllInOrder(['reread', 'reread', WindowEdit.marks]));
  });

  test('a window’s note being typed goes with its page', () async {
    final main = ReceivePort();
    final sent = <Map<Object?, Object?>>[];
    main.listen((m) => sent.add(m as Map));
    IsolateNameServer.removePortNameMapping(mainPortName);
    IsolateNameServer.registerPortWithName(main.sendPort, mainPortName);
    addTearDown(main.close);
    final marks = ScoreMarks.of(book.id)..notes.clear();
    marks.notes.add(PracticeNote(text: 'Soft', page: 2));
    marks.saveMarks();
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    ScoreWindowLink.start();
    addTearDown(ScoreWindowLink.stop);
    await pumpEventQueue();
    marks.notes.single.text = 'Softer';
    marks.noteTyped();
    (sent.first['inbox']! as SendPort).send({
      'type': 'reread',
      'moved': {
        book.id: [1, 2, 3],
      },
    });
    await pumpEventQueue();
    marks.saveTyped();
    await pumpEventQueue();
    final edit = sent.firstWhere((m) => m['type'] == WindowEdit.notes);
    Object? said(String key) {
      final n = (edit[key]! as List).single as Map;
      return (n['text'], n['page']);
    }

    expect(sent.any((m) => m['type'] == 'followed'), isTrue);
    expect(said('was'), ('Soft', 1));
    expect(said('notes'), ('Softer', 1));
  });

  test('a score a sync gives another uid takes the edits of a window that '
      'knows the old one', () async {
    ScoreWindowLink.listen();
    ScoreMarks.of(book.id).notes.clear();
    final inbox = ReceivePort();
    final heard = <Map<Object?, Object?>>[];
    inbox.listen((m) => heard.add(m as Map));
    addTearDown(inbox.close);
    final main = IsolateNameServer.lookupPortByName(mainPortName)!;
    void type(int seq, List<String> was, List<String> now) => main.send({
      'type': WindowEdit.notes,
      'uid': book.uid,
      'seq': seq,
      'inbox': inbox.sendPort,
      'was': [for (final t in was) PracticeNote(text: t).toJson()],
      'notes': [for (final t in now) PracticeNote(text: t).toJson()],
    });
    List<String> notes() => [
      for (final n in ScoreMarks.of(book.id).notes) n.text,
    ];

    await EditHold.run(() async {
      type(1, [], ['Held']);
      await pumpEventQueue();
      Library.shared.renameScoreUid(book.uid, 'theirs');
    });
    await pumpEventQueue();
    expect(notes(), ['Held']);
    type(2, ['Held'], ['Held', 'Later']);
    await pumpEventQueue();
    expect(notes(), ['Held', 'Later']);
    final answers = {for (final m in heard) ?m['seq']: m};
    for (final seq in [1, 2]) {
      expect(answers[seq]!['ok'] ?? true, isTrue);
      expect(answers[seq]!['uid'], book.uid);
    }

    heard.clear();
    ScoreMarks.of(book.id)
      ..notes.clear()
      ..notesChanged();
    main.send({'type': 'ask', 'uid': book.uid, 'inbox': inbox.sendPort});
    await pumpEventQueue();
    expect(heard.where((m) => m['uid'] == book.uid), hasLength(2));
  });
}
