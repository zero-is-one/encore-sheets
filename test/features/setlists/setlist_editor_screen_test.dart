import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/app_toast.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:encore_sheets/features/setlists/widgets/adding_line.dart';
import 'package:encore_sheets/features/setlists/widgets/running_order_pane.dart';
import 'package:encore_sheets/features/setlists/widgets/score_picker_pane.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Opens the editor from a host button; [result] gets what it closed with.
Future<List<SetlistEditorResult?>> _open(
  WidgetTester tester, {
  Setlist? setlist,
  Size size = const Size(1600, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final results = <SetlistEditorResult?>[];
  await tester.pumpWidget(
    LocalizedApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => results.add(
              await SetlistEditorScreen.open(context, setlist: setlist),
            ),
            child: const Text('host'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('host'));
  await tester.pumpAndSettle();
  return results;
}

/// Opens (or closes) the Scores dropdown.
Future<void> _toggleScores(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('add-scores')));
  await tester.pumpAndSettle();
}

/// Plays the setlist and returns its scores as saved.
Future<List<int>> _played(
  WidgetTester tester,
  List<SetlistEditorResult?> results,
) async {
  await tester.tap(find.byTooltip('Play the setlist'));
  await tester.pumpAndSettle();
  return results.last!.setlist.scoreIds;
}

final _grade3 = sampleSetlists.firstWhere((l) => l.id == 'grade3');

Finder _inOrder(String text) => find.descendant(
  of: find.byType(RunningOrderPane),
  matching: find.text(text),
);

/// Scrolls the Scores list (the last one shown) to [key] and taps it.
Future<void> _tapInList(WidgetTester tester, Key key) async {
  await tester.scrollUntilVisible(
    find.byKey(key),
    200,
    scrollable: find
        .descendant(
          of: find.byType(ScorePickerPane).last,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

/// The piece count over the running order ("2 pieces · 9 pp").
Finder _count(String pieces) => find.textContaining(
  RegExp(
    '^${RegExp.escape(pieces)}'
    r'( ·|$)',
  ),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets(
    'a new setlist opens with the Scores list; adding updates the totals',
    (tester) async {
      await _open(tester);
      expect(find.text('Untitled setlist'), findsOneWidget);
      expect(_count('0 pieces'), findsOneWidget);

      await _tapInList(tester, const ValueKey('add-1'));
      expect(_count('1 piece'), findsOneWidget);
      expect(_inOrder('Minuet in G Major'), findsOneWidget);
      expect(find.text('1 piece · 4 pp'), findsOneWidget);

      await _tapInList(tester, const ValueKey('add-2'));
      expect(_count('2 pieces'), findsOneWidget);
    },
  );

  testWidgets('a listed score shows its place; tapping it takes it out', (
    tester,
  ) async {
    await _open(tester, setlist: _grade3);
    expect(find.byType(ScorePickerPane), findsNothing);
    await _toggleScores(tester);
    expect(_inOrder(scoreById(7).title), findsOneWidget);
    await _tapInList(tester, const ValueKey('added-7'));
    expect(_inOrder(scoreById(7).title), findsNothing);
    expect(_inOrder('Minuet in G Major'), findsOneWidget);
    expect(_count('3 pieces'), findsOneWidget);
    expect(find.byKey(const ValueKey('add-7')), findsOneWidget);
  });

  testWidgets('no Perform switch, no Start: Play and Done in the top bar', (
    tester,
  ) async {
    await _open(tester, setlist: _grade3);
    expect(find.text('Start'), findsNothing);
    expect(find.text('Perform'), findsNothing);
    expect(find.byTooltip('Play the setlist'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('Folder suggests the folders setlists already use', (
    tester,
  ) async {
    Library.shared.saveSetlist(_grade3.copyWith(folder: 'Exams'));
    addTearDown(() => Library.shared.saveSetlist(_grade3));
    final results = await _open(tester);
    await tester.tap(find.byTooltip('Label, folder and notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Exams'), findsOneWidget);
    expect(find.text('1 setlist'), findsOneWidget);
    await tester.tap(find.text('Exams'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(800, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Play the setlist'));
    await tester.pumpAndSettle();
    expect(results.single!.setlist.folder, 'Exams');
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('remove takes a row out of the order; Undo puts it back', (
    tester,
  ) async {
    final results = await _open(tester, setlist: _grade3);
    expect(_count('4 pieces'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('remove-0')));
    await tester.pumpAndSettle();
    expect(_count('3 pieces'), findsOneWidget);
    expect(_inOrder('Minuet in G Major'), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(_count('4 pieces'), findsOneWidget);
    await tester.tap(find.byTooltip('Play the setlist'));
    await tester.pumpAndSettle();
    expect(results.single!.setlist.scoreIds, [1, 7, 8, 9]);
  });

  testWidgets('a score not synced yet shows as a row that can be removed', (
    tester,
  ) async {
    await _open(
      tester,
      setlist: _grade3.copyWith(
        placeholders: [(index: 1, note: 'Aria')],
        waiting: {1: 'uid-aria'},
      ),
    );
    expect(find.text('Add placeholder'), findsNothing);
    expect(_inOrder('Aria'), findsOneWidget);
    expect(_inOrder('Score not here yet'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('remove-1')));
    await tester.pumpAndSettle();
    expect(_inOrder('Aria'), findsNothing);
    expect(_count('4 pieces'), findsOneWidget);
    await tester.pump(undoToastDuration);
  });

  testWidgets('scores go in at the line; tapping a piece leaves it there', (
    tester,
  ) async {
    final results = await _open(tester, setlist: _grade3);
    expect(find.byType(AddingLine), findsNothing);
    await _toggleScores(tester);
    await tester.tap(find.byTooltip('Add at the top'));
    await tester.pumpAndSettle();
    await tester.tap(_inOrder(scoreById(8).title));
    await tester.pumpAndSettle();
    await _tapInList(tester, const ValueKey('add-2'));
    await _tapInList(tester, const ValueKey('add-3'));
    expect(await _played(tester, results), [2, 3, 1, 7, 8, 9]);
  });

  testWidgets('the line drags to a new place', (tester) async {
    final results = await _open(tester, setlist: _grade3);
    await _toggleScores(tester);
    final from = tester.getCenter(find.text('Adding here'));
    final to = tester.getCenter(_inOrder(scoreById(7).title));
    final drag = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 20));
    await drag.moveBy(const Offset(0, -20));
    await tester.pump(const Duration(milliseconds: 300));
    await drag.moveTo(Offset(from.dx, to.dy - 10));
    await tester.pump(const Duration(milliseconds: 300));
    await drag.up();
    await tester.pumpAndSettle();
    await _tapInList(tester, const ValueKey('add-2'));
    expect(await _played(tester, results), [1, 2, 7, 8, 9]);
  });

  testWidgets(
    'a score drags from the dropdown into the order',
    (tester) async {
      final results = await _open(tester, setlist: _grade3);
      await _toggleScores(tester);
      final title = find.descendant(
        of: find.byType(ScorePickerPane),
        matching: find.text('Canon in D'),
      );
      final drag = await tester.startGesture(tester.getCenter(title));
      await drag.moveBy(const Offset(-30, 0));
      await tester.pump();
      await drag.moveTo(tester.getCenter(_inOrder(scoreById(7).title)));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(await _played(tester, results), [1, 10, 7, 8, 9]);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('by touch, up and down scrolls the scores', (tester) async {
    // Short, so the sample scores don't all fit.
    final results = await _open(
      tester,
      setlist: _grade3,
      size: const Size(1600, 500),
    );
    await _toggleScores(tester);
    final row = find.descendant(
      of: find.byType(ScorePickerPane),
      matching: find.text('Canon in D'),
    );
    final before = tester.getCenter(row);
    final drag = await tester.startGesture(before);
    await drag.moveBy(const Offset(-5, -30));
    await tester.pump();
    await drag.moveBy(const Offset(-5, -30));
    await tester.pump();
    expect(tester.getCenter(row).dy, lessThan(before.dy));
    await drag.up();
    await tester.pumpAndSettle();
    expect(await _played(tester, results), [1, 7, 8, 9]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('by touch, a held score drags in any direction', (tester) async {
    final results = await _open(tester, setlist: _grade3);
    await _toggleScores(tester);
    final row = find.descendant(
      of: find.byType(ScorePickerPane),
      matching: find.text('Canon in D'),
    );
    final drag = await tester.startGesture(tester.getCenter(row));
    await tester.pump(const Duration(milliseconds: 600));
    await drag.moveBy(const Offset(0, 30));
    await tester.pump();
    await drag.moveTo(tester.getCenter(_inOrder(scoreById(7).title)));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(await _played(tester, results), [1, 10, 7, 8, 9]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Alt+Up moves the line when no piece is selected; Esc closes', (
    tester,
  ) async {
    final results = await _open(tester, setlist: _grade3);
    await _toggleScores(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    await _tapInList(tester, const ValueKey('add-2'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ScorePickerPane), findsNothing);
    expect(await _played(tester, results), [1, 7, 8, 2, 9]);
  });

  testWidgets('Sort rearranges the order once, with Undo', (tester) async {
    final results = await _open(tester, setlist: _grade3);
    await tester.tap(find.text('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Least recently played'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await _played(tester, results), [1, 7, 8, 9]);
  });

  for (final size in const [Size(820, 1180), Size(480, 800)]) {
    testWidgets('lays out at $size, dropdown shut and open', (tester) async {
      await _open(tester, setlist: _grade3, size: size);
      await tester.tap(_inOrder('Minuet in G Major'));
      await tester.pumpAndSettle();
      await _toggleScores(tester);
      expect(find.byType(ScorePickerPane), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Play returns the setlist with its scores in order', (
    tester,
  ) async {
    final results = await _open(tester, setlist: _grade3);
    await _toggleScores(tester);
    await _tapInList(tester, const ValueKey('add-2'));
    await tester.tap(find.byTooltip('Play the setlist'));
    await tester.pumpAndSettle();

    final r = results.single!;
    expect(r.action, SetlistEditorAction.play);
    expect(r.perform, isFalse);
    expect(r.setlist.name, 'Grade 3 Exam');
    expect(r.setlist.scoreIds, [1, 7, 8, 9, 2]);
  });

  testWidgets('Share is carried in the result', (tester) async {
    final results = await _open(tester, setlist: _grade3);
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(results.single!.action, SetlistEditorAction.share);
  });

  testWidgets('editing a setlist keeps when it was last played', (
    tester,
  ) async {
    final played = DateTime(2025, 3, 4);
    final saved = Library.shared.saveSetlist(
      _grade3.copyWith(id: 'new', playedAt: played),
    );
    addTearDown(() => Library.shared.deleteSetlist(saved.id));
    await _open(tester, setlist: saved);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(Library.shared.setlistById(saved.id)!.playedAt, played);
  });

  testWidgets('Back and Done return null', (tester) async {
    final results = await _open(tester, setlist: _grade3);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('host'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(results, [null, null]);
  });

  testWidgets('Alt+Down moves the selected row, Delete removes it', (
    tester,
  ) async {
    final results = await _open(tester, setlist: _grade3);
    await tester.tap(_inOrder('Minuet in G Major'));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Play the setlist'));
    await tester.pumpAndSettle();
    expect(results.single!.setlist.scoreIds, [7, 1, 8, 9]);

    await tester.tap(find.text('host'));
    await tester.pumpAndSettle();
    await tester.tap(_inOrder('Minuet in G Major'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(_inOrder('Minuet in G Major'), findsNothing);
    await tester.pump(undoToastDuration);
  });

  testWidgets('Delete and Backspace edit a focused field, not the order', (
    tester,
  ) async {
    await _open(tester, setlist: _grade3);
    await tester.tap(_inOrder('Minuet in G Major'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grade 3 Exam'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(_inOrder('Minuet in G Major'), findsOneWidget);
    expect(_count('4 pieces'), findsOneWidget);
  });

  testWidgets('narrow windows: the dropdown covers the order', (tester) async {
    final results = await _open(
      tester,
      setlist: _grade3,
      size: const Size(700, 1100),
    );
    await _toggleScores(tester);
    expect(find.byType(AddingLine), findsNothing);
    expect(find.text('Adding at the bottom'), findsOneWidget);
    await tester.tap(find.byTooltip('Add at the top'));
    await tester.pumpAndSettle();
    expect(find.text('Adding at the top'), findsOneWidget);
    await _tapInList(tester, const ValueKey('add-2'));
    expect(find.text('Added Prelude in C Major'), findsOneWidget);
    await _toggleScores(tester);
    expect(find.byType(ScorePickerPane), findsNothing);
    expect(await _played(tester, results), [2, 1, 7, 8, 9]);
    await tester.pump(undoToastDuration);
  });
}
