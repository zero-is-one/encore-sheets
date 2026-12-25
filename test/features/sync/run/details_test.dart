import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/edit_hold.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_store.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/practice/tuning.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:flutter/painting.dart' show Color, Rect;
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Different details of a score changed on two devices between syncs.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  String practice() => 'practice/${d.score.id}';

  /// Both devices with the same score; then [onA], synced, and [onB].
  Future<void> both({
    required void Function() onA,
    required void Function() onB,
    void Function()? first,
  }) async {
    await d.on('a');
    await d.import();
    first?.call();
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    onA();
    await d.sync();
    await d.on('b');
    onB();
  }

  Future<void> everywhere(void Function(String name) check) async {
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      final s = await d.sync();
      if (name == 'b') await AppStorage.flush();
      check(name);
      expect(s.failure, isNull);
    }
  }

  void rename() => d.lib.update(d.score.copyWith(title: 'New', composer: 'B'));

  group('settings saved as they started out', () {
    test('are no edit, on any device\'s tuning', () async {
      await both(
        onA: rename,
        onB: () {
          Tuning.setLast(442);
          final t = PracticeTools(scoreId: d.score.id);
          PracticeStore.save(d.score.id, t);
          t.dispose();
        },
      );
      await everywhere((name) => expect(d.score.title, 'New', reason: name));
    });

    test('by an older version of the app neither, in the score\'s '
        'key', () async {
      final m = Metronome();
      addTearDown(m.dispose);
      await both(
        first: () => d.lib.update(d.score.copyWith(keySignature: 'D major')),
        onA: rename,
        onB: () => AppStorage.write(practice(), {
          'metronome': m.toJson(),
          'tuner': {'reference': 440, 'note': 2, 'octave': 4},
          'takes': <Object?>[],
        }),
      );
      await everywhere((name) => expect(d.score.title, 'New', reason: name));
    });
  });

  /// A bookmark on the last page, called [title].
  void mark(String title) => ScoreMarks.of(d.score.id)
    ..bookmarks.add(
      Bookmark(title: title, start: 2, color: const Color(0xFF884422)),
    )
    ..changed();
  void note(String text) => ScoreMarks.of(d.score.id)
    ..notes.add(PracticeNote(text: text))
    ..changed();

  test('marks made on one device and a title corrected on another are both '
      'kept', () async {
    await both(onA: () => mark('Coda'), onB: rename);
    await everywhere((name) {
      expect(d.score.title, 'New', reason: name);
      expect(ScoreMarks.of(d.score.id).bookmarks, hasLength(1), reason: name);
    });
    // The other way round.
    d.lib.update(d.score.copyWith(title: 'Newer'));
    await d.on('a');
    note('Slower');
    await d.sync();
    await everywhere((name) {
      expect(d.score.title, 'Newer', reason: name);
      expect(ScoreMarks.of(d.score.id).notes, hasLength(1), reason: name);
    });
  });

  test('a note and a bookmark of two devices are both kept, and a bookmark '
      'deleted stays so', () async {
    await both(
      first: () => mark('Coda'),
      onA: () => note('Slower'),
      onB: () => ScoreMarks.of(d.score.id)
        ..bookmarks.clear()
        ..buttons.add(
          PageButton(
            page: 1,
            at: const Offset(.5, .5),
            label: 'Next',
            action: ButtonAction.page,
          ),
        )
        ..changed(),
    );
    await everywhere((name) {
      final marks = ScoreMarks.of(d.score.id);
      expect(marks.notes.single.text, 'Slower', reason: name);
      expect(marks.bookmarks, isEmpty, reason: name);
      expect(marks.buttons, hasLength(1), reason: name);
    });
    expect((await d.sync()).report, (here: 0, there: 0, kept: 0));
  });

  test('systems found on one device leave what another changed', () async {
    await both(
      onA: () {
        rename();
        mark('Coda');
      },
      onB: () => ScoreMarks.of(d.score.id)
        ..zones[0] = [const Rect.fromLTWH(0, 0, 1, .5)]
        ..changed(),
    );
    await everywhere((name) {
      expect(d.score.title, 'New', reason: name);
      final marks = ScoreMarks.of(d.score.id);
      expect(marks.bookmarks, hasLength(1), reason: name);
      expect(marks.zones, hasLength(1), reason: name);
    });
  });

  test('a page zoomed is no edit', () async {
    await both(
      onA: () {
        rename();
        ScoreMarks.of(d.score.id)
          ..bookmarks.add(
            Bookmark(title: 'Coda', start: 2, color: const Color(0xFF884422)),
          )
          ..changed();
      },
      onB: () => ScoreMarks.of(d.score.id)
        ..zooms[1] = const PageZoom(1.5, 0, 0)
        ..saveMarks(),
    );
    final edited = d.score.editedAt(ScoreSection.details);
    await AppStorage.flush();
    expect(d.score.editedAt(ScoreSection.details), edited);
    await everywhere((name) {
      expect(d.score.title, 'New', reason: name);
      expect(ScoreMarks.of(d.score.id).bookmarks, hasLength(1));
    });
    // Nor anything to sync.
    ScoreMarks.of(d.score.id)
      ..zooms[2] = const PageZoom(2, 0, 0)
      ..saveMarks();
    final s = await d.sync();
    expect(s.report, (here: 0, there: 0, kept: 0));
  });

  for (final marked in [false, true]) {
    test('a zoom follows its page when another device deletes one before it'
        '${marked ? ' and marks another' : ''}', () async {
      await d.on('a');
      await d.import();
      await d.sync();
      await d.on('b');
      await d.sync();
      ScoreMarks.of(d.score.id)
        ..zooms[0] = const PageZoom(2, 0, 0)
        ..zooms[2] = const PageZoom(1.5, 0, 0)
        ..landscapeZooms[1] = const PageZoom(3, 0, 0)
        ..saveMarks();

      await d.on('a');
      await d.repage(d.score, Devices.music(97), order: [1, 2]);
      if (marked) {
        ScoreMarks.of(d.score.id)
          ..bookmarks.add(
            Bookmark(title: 'Coda', start: 1, color: const Color(0xFF884422)),
          )
          ..changed();
      }
      await d.sync();
      await d.on('b');
      await d.sync();
      expect(d.score.pages, 2);
      final marks = ScoreMarks.of(d.score.id);
      expect(marks.bookmarks, hasLength(marked ? 1 : 0));
      expect(
        {for (final e in marks.zooms.entries) e.key: e.value.scale},
        {1: 1.5},
      );
      expect(marks.landscapeZooms.keys, [0]);
    });
  }

  for (final had in [false, true]) {
    test('so does one changed just before the pages do'
        '${had ? ', with others saved' : ''}', () async {
      await d.on('a');
      await d.import();
      await d.sync();
      await d.on('b');
      await d.sync();
      if (had) {
        ScoreMarks.of(d.score.id)
          ..zooms[1] = const PageZoom(3, 0, 0)
          ..landscapeZooms[1] = const PageZoom(3, 0, 0)
          ..saveMarks();
      }
      await d.on('a');
      await d.repage(d.score, Devices.music(97), order: [1, 2]);
      await d.sync();

      await d.on('b');
      EditHold.settle = () async => ScoreMarks.of(d.score.id)
        ..zooms[2] = const PageZoom(1.5, 0, 0)
        ..landscapeZooms.remove(1)
        ..zoomed();
      addTearDown(() => EditHold.settle = null);
      await d.sync();
      expect(d.score.pages, 2);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final saved = AppStorage.read('marks/${d.score.id}')!;
      expect(
        (saved['zooms']! as Map).keys,
        unorderedEquals([if (had) '0', '1']),
      );
      expect(saved['landscapeZooms'] ?? const {}, isEmpty);
    });
  }

  test('a note being typed as its page moves goes with it', () async {
    await d.on('a');
    await d.import();
    ScoreMarks.of(d.score.id)
      ..notes.addAll([
        PracticeNote(text: 'Loud', page: 0),
        PracticeNote(text: 'Soft', page: 2),
      ])
      ..notesChanged();
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    final marks = ScoreMarks.of(d.score.id);
    await d.repage(d.score, Devices.music(97), order: [1, 2]);
    marks.remapPages([1, 2]);
    await d.sync();

    await d.on('b');
    EditHold.settle = () async => ScoreMarks.of(d.score.id)
      ..notes[1].text = 'Softer'
      ..noteTyped();
    addTearDown(() => EditHold.settle = null);
    await d.sync();
    expect(d.score.pages, 2);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final notes = AppStorage.read('marks/${d.score.id}')!['notes']! as List;
    expect(
      [for (final n in notes) ((n as Map)['text'], n['page'])],
      [('Softer', 1)],
    );
  });

  test('a new tempo leaves the title and marks of another device', () async {
    await both(
      onA: rename,
      onB: () => AppStorage.write(practice(), {
        'metronome': {'bpm': 90},
      }),
    );
    await everywhere((name) {
      expect(d.score.title, 'New', reason: name);
      final saved = AppStorage.read(practice())!['metronome']! as Map;
      expect(saved['bpm'], 90, reason: name);
    });
  });
}
