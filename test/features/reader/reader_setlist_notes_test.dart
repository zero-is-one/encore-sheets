import 'package:encore_sheets/core/models/setlist_note.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/setlist_notes.dart';
import 'package:encore_sheets/features/reader/practice/notes/notes_panel.dart';
import 'package:encore_sheets/features/reader/practice/notes/notes_tab.dart';
import 'package:encore_sheets/features/reader/practice/notes/setlist_notes_panel.dart';
import 'package:encore_sheets/features/reader/practice/notes/sticky_note.dart';
import 'package:encore_sheets/features/reader/practice/pinned_tools.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_turns_helpers.dart';

/// Notes that belong to the setlist being played: the Setlist tab in the
/// practice tools' Notes, and the pinned card.
void main() {
  late List<Score> pieces;

  setUp(() {
    Library.shared = Library.sample();
    pieces = sampleScores.take(3).toList();
    for (final s in pieces) {
      ScoreMarks.of(s.id).notes.clear();
    }
    // As [pumpReader] opens it.
    Library.shared.saveSetlist(
      Setlist(
        id: 'turns',
        name: 'Turns',
        meta: '',
        scoreIds: [for (final s in pieces) s.id],
      ),
    );
    addTearDown(() => setlistNotesTab.value = false);
  });

  Setlist saved() => Library.shared.setlistById('turns')!;
  List<String> at(int slot) => [
    for (final n in saved().stickies)
      if (n.place == saved().placeAt(slot)) n.text,
  ];
  void add(int slot, String text) =>
      SetlistNotes.of(saved()).add(text, saved().placeAt(slot));

  Future<void> open(WidgetTester tester, {int slot = 0}) async {
    for (final s in pieces) {
      openPdf(s, FakePdf(2));
    }
    await pumpReader(
      tester,
      pieces,
      display: (o) => o.twoUp = false,
      slot: slot,
    );
  }

  Future<void> openNotes(WidgetTester tester) async {
    PinnedTools.shared.toggle(PracticeTool.notes);
    await settleReader(tester);
    await tester.tap(find.text('No notes on this page.'));
    await settleReader(tester);
    PinnedTools.shared.reset();
    await settleReader(tester);
  }

  final composer = find.byType(TextField).first;
  Finder inPanel(Finder f) =>
      find.descendant(of: find.byType(SetlistNotesPanel), matching: f);

  testWidgets('notes go to this piece or the whole setlist', (tester) async {
    addTearDown(PinnedTools.shared.reset);
    await open(tester);
    await openNotes(tester);
    // The score's own notes first, as without a setlist.
    expect(find.byType(NotesPanel), findsOneWidget);
    await tester.tap(find.text('Setlist'));
    await settleReader(tester);
    expect(find.byType(NotesPanel), findsNothing);
    expect(
      find.text('No notes for this piece in this setlist.'),
      findsOneWidget,
    );

    await tester.enterText(composer, 'Capo 2');
    await tester.pump();
    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(at(0), ['Capo 2']);
    expect(saved().notes, isEmpty);
    expect(inPanel(find.byType(StickyNote)), findsOneWidget);

    // The first one about all of it is the program notes.
    await tester.tap(inPanel(find.text('Whole setlist')));
    await tester.enterText(composer, 'Doors at 7');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.enterText(composer, 'Black shirts');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(saved().notes, 'Doors at 7');
    expect(at(-1), ['Black shirts']);

    // Changed from the setlist editor meanwhile.
    Library.shared.saveSetlist(saved().copyWith(notes: 'Doors at 8'));
    await tester.pump();
    expect(find.text('Doors at 8'), findsOneWidget);

    // Words are saved once typing pauses; Delete can be undone.
    await tester.tap(find.text('Capo 2'));
    await tester.pump();
    final editor = find.byType(NoteEditor);
    await tester.enterText(
      find.descendant(of: editor, matching: find.byType(TextField)),
      'Capo 3',
    );
    expect(at(0), ['Capo 2']);
    await tester.pump(const Duration(seconds: 1));
    expect(at(0), ['Capo 3']);
    await tester.tap(find.byTooltip('Delete note'));
    await tester.pump();
    expect(at(0), isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(at(0), ['Capo 3']);
    await closeReader(tester);
  });

  testWidgets("another piece's notes open in place, and go to it", (
    tester,
  ) async {
    addTearDown(PinnedTools.shared.reset);
    add(2, 'Segue');
    setlistNotesTab.value = true;
    await open(tester);
    await openNotes(tester);
    final line = find.text('3. ${pieces[2].title}');
    expect(line, findsOneWidget);
    expect(find.byType(StickyNote), findsNothing);
    await tester.tap(line);
    await tester.pump();
    expect(find.byType(StickyNote), findsOneWidget);
    await tester.tap(find.text('Go to piece'));
    await settleReader(tester);
    // Still open, on that piece's notes.
    expect(readerView(tester).page, 0);
    expect(find.text('No notes for this piece in this setlist.'), findsNothing);
    expect(line, findsNothing);
    expect(inPanel(find.text('Segue')), findsOneWidget);
    await closeReader(tester);
  });

  testWidgets('the pinned card shows what comes next on the last page', (
    tester,
  ) async {
    add(0, 'Tune down');
    add(1, 'Capo 2');
    PinnedTools.shared.toggle(PracticeTool.notes);
    addTearDown(PinnedTools.shared.reset);
    await open(tester);
    expect(find.text('Tune down'), findsOneWidget);
    expect(find.text('No notes on this page.'), findsNothing);
    expect(find.text('Capo 2'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settleReader(tester);
    expect(find.text('Tune down'), findsOneWidget);
    expect(find.text('Next · ${pieces[1].title}'), findsOneWidget);
    expect(find.text('Capo 2'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settleReader(tester);
    expect(find.text('Tune down'), findsNothing);
    expect(find.text('Capo 2'), findsOneWidget);
    expect(find.textContaining('Next ·'), findsNothing);
    await closeReader(tester);
  });

  test('a half-typed note is kept as the app closes', () {
    final notes = SetlistNotes.of(saved())
      ..draft = 'Capo 2'
      ..draftPlace = saved().placeAt(1);
    SetlistNotes.keepTyped();
    expect(at(1), ['Capo 2']);
    expect(notes.draft, isEmpty);
  });

  test('the program notes moved to a piece leave the setlist', () {
    final notes = SetlistNotes.of(saved())..add('Doors at 7', null);
    expect(saved().notes, 'Doors at 7');
    notes.move(notes.notes.single, saved().placeAt(0));
    expect(saved().notes, isEmpty);
    expect(at(0), ['Doors at 7']);
    notes.move(notes.notes.single, null);
    expect(saved().notes, 'Doors at 7');
    expect(saved().stickies, isEmpty);
  });
}
