import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/edit_hold.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_json.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Longer than typing and zooms wait to be saved.
const _wait = Duration(milliseconds: 700);

InkItem _note(String text) => InkItem(
  kind: InkKind.text,
  layer: 0,
  color: const Color(0xFF111111),
  width: 18,
  points: const [Offset(0.1, 0.1)],
  text: text,
);

/// Marks and ink another device changed behind the ones loaded (sync), as
/// it goes: written to storage, then the loaded ones forgotten.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late int id;

  setUp(() async {
    Library.shared = Library.sample();
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    dir = await Directory.systemTemp.createTemp('encore-marks-');
    await AppStorage.init(dir: dir);
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    id = Library.shared.scores.first.id;
  });
  tearDown(() async {
    await AppStorage.flush();
    AppStorage.reset();
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    await dir.delete(recursive: true);
  });

  ScoreMarks saved() => marksFromJson(id, AppStorage.read('marks/$id')!);
  List<String> texts(ScoreMarks m) => [for (final n in m.notes) n.text];

  test('a note being typed is saved over nothing sync brought', () async {
    final old = ScoreMarks.of(id)..notes.add(PracticeNote(text: 'Slow'));
    old.saveMarks();
    final mine = old.notes.single..text = 'Slower';
    old.noteTyped();
    AppStorage.write('marks/$id', {
      'splits': {'0': 0.33},
      'notes': [
        PracticeNote(text: 'Theirs').toJson(),
        PracticeNote(text: 'Slow').toJson(),
      ],
    });
    ScoreMarks.clearCache();
    final now = ScoreMarks.of(id);
    expect(now, isNot(same(old)));
    // The same note, so its editor stays open.
    expect(now.notes.first, same(mine));
    await Future<void>.delayed(_wait);
    expect(texts(saved()), ['Slower', 'Theirs']);
    expect(saved().splits, {0: 0.33});

    // Nothing of the old marks is saved any more.
    old
      ..splits[0] = 0.9
      ..changed();
    expect(saved().splits, {0: 0.33});
  });

  test('a zoom about to be saved goes on the marks sync brought', () async {
    final old = ScoreMarks.of(id)..zooms[2] = const PageZoom(2, 0, 0);
    old.zoomed();
    AppStorage.write('marks/$id', {
      'splits': {'0': 0.33},
    });
    ScoreMarks.clearCache();
    await Future<void>.delayed(_wait);
    expect(saved().zooms.keys, [2]);
    expect(saved().splits, {0: 0.33});
  });

  test('zooms and typing wait until a sync has written, however '
      'long', () async {
    ScoreMarks.of(id)
      ..zooms[2] = const PageZoom(2, 0, 0)
      ..zoomed()
      ..notes.add(PracticeNote(text: 'New'))
      ..noteTyped();
    await EditHold.run(() async {
      AppStorage.write('marks/$id', {
        'splits': {'0': 0.33},
      });
      await Future<void>.delayed(_wait);
      ScoreMarks.clearCache();
    });
    await Future<void>.delayed(_wait);
    expect(saved().zooms.keys, [2]);
    expect(texts(saved()), ['New']);
    expect(saved().splits, {0: 0.33});
  });

  for (final (what, act) in <(String, void Function(ScoreMarks m))>[
    ('the app hides', (_) => unawaited(ScoreMarks.saveWaiting())),
    ('the app closes', (_) => unawaited(UnsavedWork.saveAll())),
    ('the note is done', (m) => m.notesChanged()),
  ]) {
    test('nothing goes over what a sync is writing as $what', () async {
      final old = ScoreMarks.of(id)
        ..notes.add(PracticeNote(text: 'Soft', page: 2));
      old
        ..saveMarks()
        ..zooms[2] = const PageZoom(2, 0, 0)
        ..zoomed()
        ..notes.single.text = 'Mine'
        ..noteTyped();
      await EditHold.run(() async {
        AppStorage.write('marks/$id', {
          'notes': [
            PracticeNote(text: 'Soft', page: 1).toJson(),
            PracticeNote(text: 'Theirs').toJson(),
          ],
        });
        act(old);
        await AppStorage.flush();
        expect(texts(saved()), ['Soft', 'Theirs']);
        ScoreMarks.clearCache(
          moved: {
            id: [1, 2],
          },
        );
      });
      await Future<void>.delayed(_wait);
      expect([
        for (final n in saved().notes) (n.text, n.page),
      ], unorderedEquals([('Mine', 1), ('Theirs', null)]));
      expect(saved().zooms.keys, [1]);
    });
  }

  test(
    'closing the app waits for a sync that writes, to save a note',
    () async {
      final written = Completer<void>();
      final sync = EditHold.run(() => written.future);
      ScoreMarks.of(id)
        ..notes.add(PracticeNote(text: 'Mine'))
        ..noteTyped();
      var closed = false;
      final closing = UnsavedWork.saveAll().then((ok) => closed = ok);
      await pumpEventQueue();
      expect(closed, isFalse);
      written.complete();
      await sync;
      expect(await closing, isTrue);
      expect(texts(saved()), ['Mine']);
    },
  );

  test('marks sync left alone go on as they are', () async {
    final m = ScoreMarks.of(id)..notes.add(PracticeNote(text: 'New'));
    m.noteTyped();
    ScoreMarks.clearCache();
    expect(ScoreMarks.of(id), same(m));
    await Future<void>.delayed(_wait);
    expect(texts(saved()), ['New']);
  });

  test('a score that’s gone gets no marks back', () async {
    ScoreMarks.of(id)
      ..notes.add(PracticeNote(text: 'New'))
      ..noteTyped();
    ScoreMarks.forget(id);
    await Future<void>.delayed(_wait);
    expect(AppStorage.read('marks/$id'), isNull);
  });

  test('music cut and not pasted is never saved as cut', () {
    const box = (page: 1, rect: Rect.fromLTWH(0.1, 0.2, 0.5, 0.1));
    final s = AnnotationSession()..ink = ScoreInk.of(id);
    final m = ScoreMarks.of(id)..cutPrinted(box);
    s.copied = box;
    m.changed();
    expect(saved().cuts, isEmpty);
    // The reader closes.
    s.dispose();
    expect(m.cutting, isNull);

    // Sync in between: still cut, and pasting keeps the cut.
    m.cutPrinted(box);
    AppStorage.write('marks/$id', {
      'splits': {'0': 0.33},
    });
    ScoreMarks.clearCache();
    final now = ScoreMarks.of(id);
    expect(now, isNot(same(m)));
    expect(now.cutting, box);
    now.pastePrinted(
      PastedMusic(from: 1, rect: box.rect, page: 2, at: Offset.zero),
    );
    expect(now.cutting, isNull);
    expect(saved().cuts, [box]);
    expect(saved().pastes, hasLength(1));
  });

  group('a note being typed as sync changes the ink', () {
    late AnnotationSession s;
    late ScoreInk old;
    setUp(() {
      old = ScoreInk.of(id)..setPage(0, [_note('Breathe')]);
      s = AnnotationSession()..ink = old;
    });
    tearDown(() => s.dispose());

    ScoreInk synced(List<InkItem> items) {
      AppStorage.write('ink/$id', inkToJson({0: items}));
      ScoreInk.clearCache();
      final now = ScoreInk.of(id);
      expect(now, isNot(same(old)));
      s.inkReplaced(now);
      return now;
    }

    List<String> on(ScoreInk ink) => [for (final i in ink.on(0)) i.text];

    test('goes on the new ink', () {
      s.startText(TextEdit.create(old, 0, _note('')));
      s.textEdit!.controller.text = 'Louder';
      expect(on(synced([_note('Breathe'), _note('Soft')])), [
        'Breathe',
        'Soft',
        'Louder',
      ]);
      expect(s.textEdit, isNull);
    });

    test('changes the note it was, or is a new one if that went', () {
      s.startText(TextEdit.open(old, 0, old.on(0).single));
      s.textEdit!.controller.text = 'Breathe here';
      expect(on(synced([_note('Soft'), _note('Breathe')])), [
        'Soft',
        'Breathe here',
      ]);

      final ink = s.ink!;
      s.startText(TextEdit.open(ink, 0, ink.on(0).last));
      s.textEdit!.controller.text = 'Breathe now';
      expect(on(synced([_note('Soft')])), ['Soft', 'Breathe now']);
    });

    test('finds a note placed since the app opened, not rounded yet', () {
      const at = Offset(1 / 3, 2 / 3);
      final placed = _note('Breathe').copyWith(points: const [at]);
      old.setPage(0, [placed]);
      s.startText(TextEdit.open(old, 0, placed));
      s.textEdit!.controller.text = 'Breathe here';
      expect(on(synced([placed, _note('Soft')])), ['Breathe here', 'Soft']);
    });

    test('tells a note from the same one on another layer', () {
      SharedLayers.all.add(AnnotationLayer('Teacher', id: 2));
      addTearDown(SharedLayers.reset);
      final mine = _note('Breathe');
      s.startText(TextEdit.open(old, 0, old.on(0).single));
      s.textEdit!.controller.text = 'Breathe here';
      final now = synced([mine.onLayer(2), mine]);
      expect(on(now), ['Breathe', 'Breathe here']);
    });

    test('brings back no deleted note that wasn’t changed', () {
      s.startText(TextEdit.open(old, 0, old.on(0).single));
      expect(on(synced([_note('Soft')])), ['Soft']);
    });
  });
}
