import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/edit_hold.dart';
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
