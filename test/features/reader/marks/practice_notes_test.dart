import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/theme/sticky_colors.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:encore_sheets/features/windows/window_edits.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int id;
  setUp(() {
    Library.shared = Library.sample();
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    id = Library.shared.scores.first.id;
  });

  List<(String, int?)> shown(ScoreMarks m) => [
    for (final n in m.notes) (n.text, n.page),
  ];

  test('notes are saved with the marks, and leave no trace when empty', () {
    final m = ScoreMarks.empty(id);
    expect(marksToJson(m), isNot(contains('notes')));
    m.notes.addAll([
      PracticeNote(text: 'Page', page: 2, color: StickyColors.blue),
      PracticeNote(text: 'Score'),
    ]);
    final back = marksFromJson(id, marksToJson(m));
    expect(shown(back), [('Page', 2), ('Score', null)]);
    expect(back.notes.first.color, StickyColors.blue);
  });

  test('notes follow their pages', () {
    final m = ScoreMarks.of(id)
      ..notes.addAll([
        PracticeNote(text: 'Stays', page: 0),
        PracticeNote(text: 'Deleted', page: 1),
        PracticeNote(text: 'Moved', page: 2),
        PracticeNote(text: 'Score'),
      ])
      ..remapPages([2, null, 0]);
    expect(shown(m), [('Stays', 2), ('Moved', 0), ('Score', null)]);
  });

  test('a note being typed follows its page', () {
    final m = ScoreMarks.of(id)
      ..noteDraft = 'Typed'
      ..draftPage = 2
      ..remapPages([2, null, 0]);
    expect(m.draftPage, 0);
    // Its page is deleted.
    m
      ..remapPages([1, 2])
      ..keepDraft();
    expect(shown(m), [('Typed', null)]);
  });

  test('a piece made from a bookmark takes only its pages’ notes', () {
    final m = ScoreMarks.of(id)
      ..bookmarks.clear()
      ..notes.addAll([
        PracticeNote(text: 'In it', page: 1),
        PracticeNote(text: 'The book'),
      ])
      ..bookmarks.add(
        Bookmark(
          title: 'Misty',
          start: 1,
          color: const Color(0xFFF59E0B),
          ownItem: true,
        ),
      )
      ..changed();
    final item = Library.shared.scoreByUid(m.bookmarks.single.item)!;
    expect(shown(ScoreMarks.of(item.id)), [('In it', 0)]);
    expect(m.notes, hasLength(2));
  });

  test('a score window’s notes are saved by the main app', () {
    final window = ScoreMarks.empty(id)
      ..notes.add(PracticeNote(text: 'From the window', page: 3));
    final uid = Library.shared.byId(id).uid;
    final saved = applyWindowEdit(notesEdit(window, uid));
    expect(shown(ScoreMarks.of(id)), [('From the window', 3)]);
    final open = window.notes.single;
    window.adoptNotes([PracticeNote(text: 'Saved', page: 3)]);
    expect(window.notes.single, same(open));
    expect(open.text, 'Saved');
    expect(saved?['type'], WindowEdit.marks);
  });

  test('two notes that say the same both stay', () {
    PracticeNote blank() => PracticeNote(text: '');
    final old = ScoreMarks.empty(id)..notes.addAll([blank(), blank()]);
    final read = ScoreMarks.empty(id)..notes.addAll([blank(), blank()]);
    // ignore: invalid_use_of_protected_member
    read.takeOverNotes(old, [blank(), blank()]);
    expect(read.notes, hasLength(2));
    expect(read.notes.first, same(old.notes.first));
    expect(read.notes.last, same(old.notes.last));
    final fresh = ScoreMarks.empty(id)..takeOverNotes(old, const []);
    expect(fresh.notes, hasLength(2));
  });

  test('a note added or deleted elsewhere leaves an open one itself', () {
    final m = ScoreMarks.empty(id)
      ..notes.addAll([
        PracticeNote(text: 'A', page: 0),
        PracticeNote(text: 'B'),
      ]);
    final [a, b] = [...m.notes];
    m.adoptNotes([
      PracticeNote(text: 'New', page: 0),
      PracticeNote(text: 'A, longer', page: 0),
      PracticeNote(text: 'B'),
    ]);
    expect(shown(m), [('New', 0), ('A, longer', 0), ('B', null)]);
    expect(m.notes[1], same(a));
    expect(m.notes[2], same(b));
    m.adoptNotes([PracticeNote(text: 'B')]);
    expect(m.notes.single, same(b));
  });

  test('closing the app saves a note being typed and a zoom', () async {
    final dir = await Directory.systemTemp.createTemp('practice_notes_test');
    await AppStorage.init(dir: dir);
    addTearDown(() async {
      ScoreMarks.forget(1);
      ScoreMarks.forget(2);
      UnsavedWork.savers.clear();
      UnsavedWork.closers.clear();
      AppStorage.reset();
      await dir.delete(recursive: true);
    });
    var told = 0;
    ScoreMarks.of(1)
      ..notes.add(PracticeNote(text: 'Typed'))
      ..addListener(() => told++)
      ..noteTyped();
    ScoreMarks.of(2)
      ..noteDraft = 'Not added yet'
      ..draftPage = 3
      ..zooms[0] = const PageZoom(2, -0.5, -0.5)
      ..zoomed();
    await UnsavedWork.saveAll();
    expect(AppStorage.read('marks/1')?['notes'], hasLength(1));
    expect(AppStorage.read('marks/2')?['zooms'], hasLength(1));
    expect(shown(ScoreMarks.of(2)), [('Not added yet', 3)]);
    expect(AppStorage.read('marks/2')?['notes'], hasLength(1));
    expect(told, 0);
  });
}
