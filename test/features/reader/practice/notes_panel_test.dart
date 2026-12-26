import 'package:encore_sheets/core/theme/sticky_colors.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/notes/notes_panel.dart';
import 'package:encore_sheets/features/reader/practice/notes/sticky_note.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late ScoreMarks marks;
  late ValueNotifier<int> page;
  setUp(() {
    marks = ScoreMarks.empty(1);
    page = ValueNotifier(1);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool spread = false,
    Size size = const Size(1000, 800),
    double keyboard = 0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 299,
              child: ValueListenableBuilder(
                valueListenable: page,
                builder: (context, p, _) => NotesPanel(
                  marks: marks,
                  page: p,
                  lastPage: spread ? p + 1 : p,
                  top: 62,
                  onShowPage: (to) => page.value = to,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  PracticeNote note(String text, [int? page]) {
    final n = PracticeNote(text: text, page: page);
    marks.notes.add(n);
    return n;
  }

  final composer = find.byType(TextField).first;
  Finder inEditor(Finder f) =>
      find.descendant(of: find.byType(NoteEditor), matching: f);

  testWidgets('a note goes to this page or the whole score', (tester) async {
    await pump(tester);
    expect(find.text('No notes on this page.'), findsOneWidget);
    await tester.enterText(composer, 'Count the rests');
    await tester.pump();
    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(marks.notes.single.page, 1);
    expect(find.text('No notes on this page.'), findsNothing);

    await tester.tap(find.text('Whole score'));
    await tester.enterText(composer, 'Steady tempo');
    // Enter adds too.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(marks.notes.first.text, 'Steady tempo');
    expect(marks.notes.first.page, isNull);
    expect(marks.noteDraft, '');
  });

  testWidgets('a note not added yet becomes one as the app closes', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(composer, 'Count the rests');
    await tester.tap(find.text('Whole score'));
    marks.keepDraft();
    await tester.pump();
    expect(marks.notes.single.text, 'Count the rests');
    expect(marks.notes.single.page, isNull);
    // Still open: it isn't in the field too.
    expect(tester.widget<TextField>(composer).controller!.text, '');
  });

  testWidgets('a note not added yet stays for the whole score when the panel '
      'opens again', (tester) async {
    await pump(tester);
    await tester.enterText(composer, 'Count the rests');
    await tester.tap(find.text('Whole score'));
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    // Built again, as by a resized window.
    await pump(tester);
    marks.keepDraft();
    await tester.pump();
    expect(marks.notes.single.page, isNull);
  });

  testWidgets('other pages are folded, and open in place', (tester) async {
    note('Here', 1);
    note('Softer', 0);
    note('Hands apart', 3);
    note('Key change', 3);
    await pump(tester);
    expect(find.text('Page 1'), findsOneWidget);
    expect(find.byType(StickyNote), findsOneWidget);

    await tester.tap(find.text('Page 4'));
    await tester.pump();
    expect(find.text('Key change'), findsOneWidget);
    expect(page.value, 1);

    await tester.tap(find.text('Go to page'));
    await tester.pump();
    expect(page.value, 3);
    // Now this page's, and the page left behind is folded.
    expect(find.text('Page 4'), findsNothing);
    expect(find.text('Page 2'), findsOneWidget);
    expect(find.byType(StickyNote), findsNWidgets(2));
  });

  testWidgets('a note is edited, recolored and moved', (tester) async {
    final n = note('Old words', 1);
    await pump(tester);
    await tester.tap(find.text('Old words'));
    await tester.pump();
    await tester.enterText(inEditor(find.byType(TextField)), 'New words');
    expect(n.text, 'New words');
    await tester.tap(find.byTooltip('Pink'));
    await tester.pump();
    expect(n.color, StickyColors.pink);

    await tester.tap(inEditor(find.text('Whole score')));
    await tester.pump();
    expect(n.page, isNull);
    // Still open, with its words, under the other heading.
    expect(inEditor(find.text('New words')), findsOneWidget);
    await tester.tap(inEditor(find.text('This page')));
    await tester.pump();
    expect(n.page, 1);
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(find.byType(NoteEditor), findsNothing);
    expect(find.text('New words'), findsOneWidget);
  });

  testWidgets('Escape puts the old words back', (tester) async {
    final n = note('Old words', 1);
    await pump(tester);
    await tester.tap(find.text('Old words'));
    await tester.pump();
    await tester.enterText(inEditor(find.byType(TextField)), 'Oops');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(n.text, 'Old words');
    expect(find.byType(NoteEditor), findsNothing);
  });

  testWidgets('a deleted or emptied note comes back with Undo', (tester) async {
    note('First', 1);
    final n = note('Second', 1);
    await pump(tester);
    await tester.tap(find.text('Second'));
    await tester.pump();
    await tester.tap(find.byIcon(TablerIcons.trash));
    await tester.pump();
    expect(marks.notes, hasLength(1));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(marks.notes[1], n);

    await tester.tap(find.text('Second'));
    await tester.pump();
    await tester.enterText(inEditor(find.byType(TextField)), '  ');
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(marks.notes, hasLength(1));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(marks.notes[1].text, 'Second');
  });

  testWidgets('a spread shows both its pages’ notes', (tester) async {
    note('Left', 1);
    note('Right', 2);
    await pump(tester, spread: true);
    expect(find.text('These pages'), findsOneWidget);
    expect(find.byType(StickyNote), findsNWidgets(2));
    expect(find.text('OTHER PAGES'), findsNothing);
  });

  testWidgets('a long list fits above the keyboard', (tester) async {
    for (var i = 0; i < 30; i++) {
      note('Note $i', 1);
    }
    await pump(tester, size: const Size(1100, 700), keyboard: 330);
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(NotesPanel)).height,
      lessThanOrEqualTo(700 - 62 - 330),
    );
  });
}
