import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_cover.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/browse/select_check.dart';
import 'package:encore_sheets/features/trash/trash.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _first = 'Minuet in G Major';
const _second = 'Prelude in C Major';

Future<void> _pump(WidgetTester tester) async {
  // Tall enough to list every score: they sort by title, so the two
  // Bach scores aren't at the top.
  tester.view.physicalSize = const Size(1200, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: ScoresPopover(
          current: sampleScores.first,
          top: 0,
          onDismiss: () {},
          onEditMetadata: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Text [text] (or, with [contains], text containing it) outside any
/// [ScoreCover] (covers once printed titles and composers; now pictures).
Finder _row(String text, {bool contains = false}) =>
    find.byElementPredicate((e) {
      final w = e.widget;
      final data = w is Text ? w.data ?? w.textSpan?.toPlainText() : null;
      if (data == null || !(contains ? data.contains(text) : data == text)) {
        return false;
      }
      var outside = true;
      e.visitAncestorElements((a) {
        if (a.widget is ScoreCover) outside = false;
        return outside;
      });
      return outside;
    });

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Enters select mode and selects the two Bach scores.
Future<void> _selectTwo(WidgetTester tester) async {
  await _tap(tester, find.byTooltip('Select'));
  await _tap(tester, _row(_first));
  await _tap(tester, _row(_second));
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  // The library is shared: start each test from the sample library.
  setUp(() => Library.shared = Library.sample());

  testWidgets('select mode shows checkboxes and hides the ⋯ buttons', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(SelectCheck), findsNothing);
    expect(find.byTooltip('More'), findsWidgets);

    await _tap(tester, find.byTooltip('Select'));
    expect(find.byType(SelectCheck), findsWidgets);
    expect(find.byTooltip('More'), findsNothing);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Select all'), findsOneWidget);
    expect(find.text('0 selected'), findsOneWidget);
    // Nothing selected yet: no bar.
    expect(find.text('Edit details'), findsNothing);

    await _tap(tester, find.text('Cancel'));
    expect(find.byType(SelectCheck), findsNothing);
    expect(find.text('Scores  16'), findsOneWidget);
  });

  testWidgets('long-pressing a score starts select mode with it selected', (
    tester,
  ) async {
    await _pump(tester);
    await tester.longPress(_row(_first));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Edit details'), findsOneWidget);
    // The header's tools step aside in select mode.
    expect(find.byTooltip('Search'), findsNothing);
  });

  testWidgets('the dropdown switches between compact and cover tiles', (
    tester,
  ) async {
    await _pump(tester);
    // Compact by default: no covers.
    expect(find.byType(ScoreCover), findsNothing);
    await _tap(tester, find.byTooltip('Sort and layout'));
    expect(find.text('LAYOUT'), findsOneWidget);
    await _tap(tester, find.text('Cover tiles'));
    expect(find.byType(ScoreCover), findsWidgets);
  });

  testWidgets('selecting two rows shows the count and the bar', (tester) async {
    await _pump(tester);
    await _selectTwo(tester);
    expect(find.text('2 selected'), findsOneWidget);
    for (final label in ['Edit details', 'Add to setlist', 'Share']) {
      expect(find.text(label), findsOneWidget);
    }

    // Tapping again deselects.
    await _tap(tester, _row(_second));
    expect(find.text('1 selected'), findsOneWidget);
  });

  testWidgets('delete moves the scores to Trash at once, and Undo brings '
      'them back', (tester) async {
    await _pump(tester);
    await _selectTwo(tester);
    await _tap(tester, find.text('Delete'));
    expect(Trash.shared.contains(1), isTrue);
    expect(_row(_first), findsNothing);
    expect(_row(_second), findsNothing);
    // Back out of select mode.
    expect(find.byTooltip('Select'), findsOneWidget);
    expect(find.byType(SelectCheck), findsNothing);

    expect(find.text('Moved 2 scores to Trash'), findsOneWidget);
    await _tap(tester, find.text('Undo'));
    expect(Trash.shared.contains(1), isFalse);
    expect(_row(_first), findsOneWidget);
    expect(_row(_second), findsOneWidget);
    expect(find.text('Moved 2 scores to Trash'), findsNothing);
  });

  testWidgets('edit details appends a tag and sets the composer on both', (
    tester,
  ) async {
    await _pump(tester);
    await _selectTwo(tester);
    await _tap(tester, find.text('Edit details'));
    expect(find.text('Edit 2 scores'), findsOneWidget);

    // Their tags differ: Replace shows "Mixed".
    await _tap(tester, find.text('Replace'));
    expect(find.text('Mixed'), findsOneWidget);
    await _tap(tester, find.text('Append'));

    await tester.enterText(
      find.widgetWithText(TextField, 'Tags to add'),
      'Encore',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'J. S. Bach'),
      'Johann Sebastian Bach',
    );
    await _tap(tester, find.text('Save'));
    expect(find.text('Edit 2 scores'), findsNothing);
    expect(_row('Johann Sebastian Bach', contains: true), findsNWidgets(2));

    // The new tag is searchable on both scores, and only them.
    await _tap(tester, find.text('Cancel'));
    await _tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'encore');
    await tester.pumpAndSettle();
    expect(_row(_first), findsOneWidget);
    expect(_row(_second), findsOneWidget);
    expect(find.byType(SelectCheck), findsNothing);
    expect(find.text('Scores  2'), findsOneWidget);
  });
}
