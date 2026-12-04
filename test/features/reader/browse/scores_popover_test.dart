import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/filters/filter_drawer.dart';
import 'package:encore_sheets/features/reader/browse/score_index_rail.dart';
import 'package:encore_sheets/features/reader/browse/score_list.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/browse/score_sections.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  ValueChanged<Score>? onEditMetadata,
}) async {
  tester.view.physicalSize = const Size(1200, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: ScoresPopover(
          current: sampleScores.first,
          top: 0,
          onDismiss: () {},
          onEditMetadata: onEditMetadata ?? (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Picks sort [label] from the sort menu, whose tooltip names the current
/// sort (Title A–Z, the default).
Future<void> _sortBy(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Sort and layout'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// Taps the rail where [letter] sits.
Future<void> _tapRail(WidgetTester tester, String letter) async {
  final rail = tester.getRect(find.byType(ScoreIndexRail));
  final i = indexLetters.indexOf(letter);
  await tester.tapAt(
    Offset(
      rail.center.dx,
      rail.top + (i + 0.5) / indexLetters.length * rail.height,
    ),
  );
  await tester.pumpAndSettle();
}

Finder _header(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(ScoreSectionHeader),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  // Each library remembers its list's sort: start each test afresh.
  setUp(() => Library.shared = Library.sample());

  testWidgets('scores sort by title by default; Recently opened is gone', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(ScoreIndexRail), findsOneWidget);
    expect(find.byType(ScoreSectionHeader), findsWidgets);
    await tester.tap(find.byTooltip('Sort and layout'));
    await tester.pumpAndSettle();
    expect(find.text('Composer'), findsWidgets);
    expect(find.text('Recently opened'), findsNothing);
  });

  testWidgets('no rail or headers in page-count order', (tester) async {
    await _pump(tester);
    await _sortBy(tester, 'Page count');
    expect(find.byType(ScoreIndexRail), findsNothing);
    expect(find.byType(ScoreSectionHeader), findsNothing);
  });

  testWidgets('title sort shows the rail; a letter jumps to its section', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(ScoreIndexRail), findsOneWidget);

    await _tapRail(tester, 'G');
    expect(tester.getTopLeft(_header('G')).dy, closeTo(0, 2));
  });

  testWidgets('composer sort heads sections with composers', (tester) async {
    // Cover tiles: tall enough to scroll Debussy to the top.
    ScoreBrowse.of('').layout = ListLayout.list;
    await _pump(tester);
    await _sortBy(tester, 'Composer');
    expect(_header('J. S. Bach'), findsOneWidget);

    await _tapRail(tester, 'D');
    expect(tester.getTopLeft(_header('Claude Debussy')).dy, closeTo(0, 2));
  });

  testWidgets('search stays hidden until its button opens it', (tester) async {
    await _pump(tester);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Filters narrow the list and show as removable chips', (
    tester,
  ) async {
    await _pump(tester);
    final baroque = sampleScores.where((s) => s.era == 'Baroque').length;

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baroque'));
    await tester.pumpAndSettle();
    final show = baroque == 1 ? 'Show 1 score' : 'Show $baroque scores';
    expect(find.text(show), findsOneWidget);

    await tester.tap(find.text(show));
    await tester.pumpAndSettle();
    expect(find.text('GENRE'), findsNothing);
    expect(find.byType(ScoreListRow), findsNWidgets(baroque));

    // The chip removes the filter.
    await tester.tap(find.text('Baroque'));
    await tester.pumpAndSettle();
    expect(find.text('Clear all'), findsNothing);
  });

  testWidgets('the Created filter offers recent days and a calendar', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();

    final custom = find.text('Custom range…');
    await tester.scrollUntilVisible(
      custom,
      200,
      scrollable: find
          .descendant(
            of: find.byType(FilterDrawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(find.text('Created between'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Created between'), findsNothing);

    // The sample scores record no date added, so none were added lately.
    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    expect(find.text('No matching scores'), findsOneWidget);
  });

  testWidgets('a row ⋯ toggles favorite and opens add to setlist', (
    tester,
  ) async {
    await _pump(tester);
    // The first row by title, Arabesque No. 1, isn't a favorite.
    Future<void> openMenu() async {
      await tester.tap(find.byTooltip('More').first);
      await tester.pumpAndSettle();
    }

    await openMenu();
    await tester.tap(find.text('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Add to favorites'), findsNothing);

    await openMenu();
    expect(find.text('Remove from favorites'), findsOneWidget);
    await tester.tap(find.text('Add to setlist'));
    await tester.pumpAndSettle();
    expect(find.text('ADD TO SETLIST'), findsOneWidget);
  });

  testWidgets('a row ⋯ Edit metadata asks for that score', (tester) async {
    Score? edited;
    await _pump(tester, onEditMetadata: (s) => edited = s);
    final first = tester.widget<ScoreListRow>(find.byType(ScoreListRow).first);
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit metadata'));
    await tester.pumpAndSettle();
    expect(edited?.id, first.score.id);
  });
}
