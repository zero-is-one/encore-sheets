import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:encore_sheets/features/setlists/widgets/running_order_pane.dart';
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

final _grade3 = sampleSetlists.firstWhere((l) => l.id == 'grade3');

Finder _inOrder(String text) => find.descendant(
  of: find.byType(RunningOrderPane),
  matching: find.text(text),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('a new setlist starts empty; adding updates the totals', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('Untitled setlist'), findsOneWidget);
    expect(find.text('0 pieces · 0 min total'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('add-1')));
    await tester.pumpAndSettle();
    expect(find.text('1 piece · 4 min total'), findsOneWidget);
    expect(_inOrder('Minuet in G Major'), findsOneWidget);
    expect(_inOrder('4:12'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('add-2')));
    await tester.pumpAndSettle();
    expect(find.text('2 pieces · 7 min total'), findsOneWidget);
  });

  testWidgets('remove takes a row out of the order', (tester) async {
    await _open(tester, setlist: _grade3);
    expect(find.textContaining('4 pieces'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('remove-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 pieces'), findsOneWidget);
    expect(_inOrder('Minuet in G Major'), findsNothing);
  });

  testWidgets('a placeholder is filled by choosing a score', (tester) async {
    await _open(tester);
    await tester.tap(find.text('Add placeholder'));
    await tester.pumpAndSettle();
    expect(find.text('Placeholder · tap to choose'), findsOneWidget);
    expect(find.text('0 pieces · 0 min total'), findsOneWidget);

    await tester.tap(find.text('Placeholder · tap to choose'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a score'), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(Dialog),
            // The cover prints the title too; the row's label comes last.
            matching: find.text('Prelude in C Major'),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Placeholder · tap to choose'), findsNothing);
    expect(_inOrder('Prelude in C Major'), findsOneWidget);
    expect(find.textContaining('1 piece ·'), findsOneWidget);
  });

  testWidgets('Play returns the setlist with its scores in order', (
    tester,
  ) async {
    final results = await _open(tester, setlist: _grade3);
    await tester.tap(find.byKey(const ValueKey('add-2')));
    await tester.tap(find.text('Add placeholder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play').last);
    await tester.pumpAndSettle();

    final r = results.single!;
    expect(r.action, SetlistEditorAction.play);
    expect(r.perform, isFalse);
    expect(r.setlist.name, 'Grade 3 Exam');
    expect(r.setlist.scoreIds, [1, 7, 8, 9, 2]);
  });

  testWidgets('Perform switch and Share are carried in the result', (
    tester,
  ) async {
    final results = await _open(tester, setlist: _grade3);
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(results.single!.action, SetlistEditorAction.share);

    await tester.tap(find.text('host'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Start in performance mode'));
    await tester.pump();
    await tester.tap(find.text('Play').first);
    await tester.pumpAndSettle();
    expect(results.last!.perform, isTrue);
  });

  testWidgets('Back returns null', (tester) async {
    final results = await _open(tester, setlist: _grade3);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(results, [null]);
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
    await tester.tap(find.text('Play').last);
    await tester.pumpAndSettle();
    expect(results.single!.setlist.scoreIds, [7, 1, 8, 9]);

    await tester.tap(find.text('host'));
    await tester.pumpAndSettle();
    await tester.tap(_inOrder('Minuet in G Major'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(_inOrder('Minuet in G Major'), findsNothing);
  });

  testWidgets('narrow windows add scores from a bottom sheet', (tester) async {
    await _open(tester, size: const Size(700, 1100));
    await tester.tap(find.text('Add scores'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(_inOrder('Minuet in G Major'), findsOneWidget);
    expect(find.textContaining('1 piece ·'), findsOneWidget);
  });
}
