import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_cover.dart';
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/library/categories/categories_link.dart';
import 'package:encore_sheets/features/reader/browse/batch_edit_fields.dart';
import 'package:encore_sheets/features/reader/browse/batch_edit_panel.dart';
import 'package:encore_sheets/features/reader/browse/delete_with_undo.dart';
import 'package:encore_sheets/features/reader/browse/filters/filter_drawer.dart';
import 'package:encore_sheets/features/reader/browse/score_selection.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/browse/select_bar.dart';
import 'package:encore_sheets/features/reader/browse/select_check.dart';
import 'package:encore_sheets/features/trash/trash.dart';
import 'package:flutter/services.dart';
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
    // In the heading and in the bar.
    expect(find.text('1 selected'), findsNWidgets(2));
    expect(find.text('Edit details'), findsOneWidget);
    // The header's tools step aside in select mode.
    expect(find.byTooltip('Search'), findsNothing);
  });

  testWidgets('rows have no covers, and the dropdown only sorts', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(ScoreCover), findsNothing);
    await _tap(tester, find.byTooltip('Sort by'));
    expect(find.text('SORT BY'), findsOneWidget);
    expect(find.text('LAYOUT'), findsNothing);
    expect(find.text('Cover tiles'), findsNothing);
  });

  testWidgets('selecting two rows shows the count and the bar', (tester) async {
    await _pump(tester);
    await _selectTwo(tester);
    expect(
      find.descendant(
        of: find.byType(SelectBar),
        matching: find.text('2 selected'),
      ),
      findsOneWidget,
    );
    for (final label in ['Edit details', 'Add to setlist', 'Share']) {
      expect(find.text(label), findsOneWidget);
    }

    // Tapping again deselects.
    await _tap(tester, _row(_second));
    expect(find.text('1 selected'), findsNWidgets(2));
  });

  testWidgets('Select all turns into Select none once all are selected', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    expect(find.text('Select none'), findsNothing);
    await _tap(tester, find.text('Select all'));
    expect(find.text('Select all'), findsNothing);
    await _tap(tester, find.text('Select none'));
    expect(find.byType(SelectBar), findsNothing);
    expect(find.text('Select all'), findsOneWidget);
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

  testWidgets('a selected score erased meanwhile leaves the selection', (
    tester,
  ) async {
    await _pump(tester);
    await _selectTwo(tester);
    await _tap(tester, find.text('Edit details'));
    expect(find.byType(BatchEditPanel), findsOneWidget);
    void erase(int id) => Library.shared
      ..trashScores([id])
      ..eraseFromTrash(id);
    erase(1);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<BatchEditPanel>(find.byType(BatchEditPanel)).scores,
      hasLength(1),
    );
    erase(2);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(BatchEditPanel), findsNothing);
    expect(find.text('0 selected'), findsOneWidget);
  });

  testWidgets('a score window only opens scores: it saves nothing', (
    tester,
  ) async {
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    await _pump(tester);
    expect(find.byTooltip('Select'), findsNothing);
    await _tap(tester, find.byTooltip('Filters'));
    await tester.drag(find.byType(FilterDrawer), const Offset(0, -9000));
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesLink), findsNothing);
    await _tap(tester, find.textContaining(RegExp(r'^Show \d+ scores')));
    await tester.longPress(_row(_first));
    // (The menu's page goes on loading.)
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SelectCheck), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('Undo of a book deleted with one of its pieces brings back all '
      'of them', (tester) async {
    final lib = Library.shared;
    final book = lib.scores.first;
    for (final id in [901, 902]) {
      lib.add(
        Score(id: id, title: 'Piece $id', composer: '', parent: book.uid),
      );
    }
    await _pump(tester);
    final context = tester.element(find.byType(ScoresPopover));
    // The piece was ticked first.
    trashScoresWithUndo(context, [901, book.id]);
    await tester.pumpAndSettle();
    expect(lib.isTrashed(902), isTrue);
    await _tap(tester, find.text('Undo'));
    expect([
      for (final id in [901, 902, book.id]) lib.isTrashed(id),
    ], everyElement(isFalse));
  });

  testWidgets(
    'edit details: a tag added and one given to both, the composer replaced',
    (tester) async {
      await _pump(tester);
      await _selectTwo(tester);
      await _tap(tester, find.text('Edit details'));
      expect(find.text('Edit 2 scores'), findsOneWidget);

      // Both have Recital; only the Minuet has Grade 3.
      Finder row(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byType(BatchField),
      );
      expect(
        find.descendant(of: row('Tags'), matching: find.text('1 of 2')),
        findsOneWidget,
      );
      // Tapping the half chip gives Grade 3 to both.
      await _tap(
        tester,
        find.descendant(of: row('Tags'), matching: find.text('Grade 3')),
      );
      expect(find.text('1 of 2'), findsNothing);

      Future<void> type(String label, String text) async {
        await _tap(
          tester,
          find.descendant(of: row(label), matching: find.text('Add')),
        );
        await tester.enterText(
          find.descendant(of: row(label), matching: find.byType(TextField)),
          text,
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      await type('Tags', 'Encore');
      await _tap(tester, find.byTooltip('Remove J. S. Bach'));
      await type('Composers', 'Johann Sebastian Bach');
      // Esc hides the suggestions still open under the field.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save'));
      expect(find.text('Edit 2 scores'), findsNothing);
      expect(_row('Johann Sebastian Bach', contains: true), findsNWidgets(2));
      for (final title in [_first, _second]) {
        final s = Library.shared.scores.firstWhere((s) => s.title == title);
        expect(s.composers, ['Johann Sebastian Bach']);
        expect(s.tags, containsAll(['Recital', 'Grade 3', 'Encore']));
      }

      // The new tag is searchable on both scores, and only them.
      await _tap(tester, find.text('Cancel'));
      await _tap(tester, find.byTooltip('Search'));
      await tester.enterText(find.byType(TextField), 'encore');
      await tester.pumpAndSettle();
      expect(_row(_first), findsOneWidget);
      expect(_row(_second), findsOneWidget);
      expect(find.byType(SelectCheck), findsNothing);
      expect(find.text('Scores  2'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  test('a batch edit dates only the scores it changes', () {
    final lib = Library.shared;
    final [a, b, ...] = lib.scores;
    lib
      ..update(a.copyWith(rating: 4))
      ..update(b.copyWith(rating: 2));
    final before = [lib.byId(a.id), lib.byId(b.id)];
    ScoreEdits().apply([a.id, b.id], const BatchEdit());
    expect([lib.byId(a.id), lib.byId(b.id)], before);
    ScoreEdits().apply([a.id, b.id], const BatchEdit(rating: 4));
    expect(lib.byId(a.id), same(before.first));
    expect(lib.byId(b.id).rating, 4);
    expect(lib.byId(b.id), isNot(same(before.last)));
  });

  testWidgets('tapping beside edited details asks before discarding', (
    tester,
  ) async {
    await _pump(tester);
    await _selectTwo(tester);
    await _tap(tester, find.text('Edit details'));
    Future<void> tapBeside() async {
      final panel = tester.getRect(find.byType(BatchEditPanel));
      await tester.tapAt(Offset(panel.left - 20, panel.center.dy));
      await tester.pumpAndSettle();
    }

    // Nothing changed yet: a tap beside it just closes it.
    await tapBeside();
    expect(find.text('Edit 2 scores'), findsNothing);

    await _tap(tester, find.text('Edit details'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(BatchEditPanel),
        matching: find.text('Grade 3'),
      ),
    );
    await tapBeside();
    expect(find.text('Discard changes?'), findsOneWidget);
    await _tap(tester, find.text('Keep editing'));
    expect(find.text('Edit 2 scores'), findsOneWidget);

    await tapBeside();
    await _tap(tester, find.text('Discard'));
    expect(find.text('Edit 2 scores'), findsNothing);
    final prelude = Library.shared.scores.firstWhere((s) => s.title == _second);
    expect(prelude.tags, isNot(contains('Grade 3')));
  });
}
