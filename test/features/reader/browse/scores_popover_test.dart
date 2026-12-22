import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/filters/filter_drawer.dart';
import 'package:encore_sheets/features/reader/browse/menu_page_preview.dart';
import 'package:encore_sheets/features/reader/browse/row_menu.dart';
import 'package:encore_sheets/features/reader/browse/score_index_rail.dart';
import 'package:encore_sheets/features/reader/browse/score_list.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/browse/score_row_menu.dart';
import 'package:encore_sheets/features/reader/browse/score_sections.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  ValueChanged<Score>? onEditMetadata,
  void Function(Score score, int? page)? onNewWindow,
  double width = 1200,
  double height = 700,
}) async {
  tester.view.physicalSize = Size(width, height);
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
          onNewWindow: onNewWindow,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Picks sort [label] from the sort menu, whose tooltip names the current
/// sort (Title A–Z, the default).
Future<void> _sortBy(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Sort by'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// Taps the rail where [letter] sits.
Future<void> _tapRail(WidgetTester tester, String letter) async {
  final rail = tester.getRect(find.byType(ScoreIndexRail));
  final reversed = tester
      .widget<ScoreIndexRail>(find.byType(ScoreIndexRail))
      .reversed;
  final i = (reversed ? indexLetters.reversed.toList() : indexLetters).indexOf(
    letter,
  );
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
    await tester.tap(find.byTooltip('Sort by'));
    await tester.pumpAndSettle();
    expect(find.text('Composer'), findsWidgets);
    expect(find.text('Recently opened'), findsNothing);
    expect(find.text('Page count'), findsNothing);
    expect(find.text('LAYOUT'), findsNothing);
  });

  testWidgets('no rail or headers in rating order', (tester) async {
    await _pump(tester);
    await _sortBy(tester, 'Rating');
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

  testWidgets('a letter jump hides a header that had come back', (
    tester,
  ) async {
    await _pump(tester, height: 400);
    await _tapRail(tester, 'S');
    final list = find.byType(CustomScrollView).first;
    await tester.timedDrag(
      list,
      const Offset(0, 100),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Sort by').hitTestable(), findsOneWidget);

    await _tapRail(tester, 'G');
    expect(find.byTooltip('Sort by').hitTestable(), findsNothing);
    expect(tester.getTopLeft(_header('G')).dy, closeTo(0, 2));
  });

  testWidgets('searching from far down keeps the field and shows the first '
      'match', (tester) async {
    await _pump(tester, height: 400);
    await _tapRail(tester, 'S');
    final list = find.byType(CustomScrollView).first;
    await tester.timedDrag(
      list,
      const Offset(0, 100),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField).hitTestable(), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'a');
    await tester.pumpAndSettle();
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    expect(position.pixels, 0);
  });

  testWidgets('the order button flips the list and its rail', (tester) async {
    await _pump(tester);
    double top(String label) => tester.getTopLeft(_header(label)).dy;
    expect(top('A'), lessThan(top('G')));

    await tester.tap(find.byTooltip('Ascending'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Descending'), findsOneWidget);
    final rail = tester.widget<ScoreIndexRail>(find.byType(ScoreIndexRail));
    expect(rail.reversed, isTrue);
    // A is now at the end: its letter, at the rail's bottom, scrolls there.
    await _tapRail(tester, 'A');
    expect(top('A'), inInclusiveRange(0, 700));
    expect(top('A'), greaterThan(0));
  });

  testWidgets('composer sort heads sections with composers', (tester) async {
    // Short enough to scroll Debussy to the top.
    await _pump(tester, height: 400);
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

  testWidgets('a search with no matches says so and can be cleared', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zzqx');
    await tester.pumpAndSettle();
    expect(find.byType(ScoreListRow), findsNothing);
    expect(find.text('No scores match “zzqx”'), findsOneWidget);
    expect(find.text('Clear filters'), findsNothing);

    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('No scores match “zzqx”'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(ScoreListRow), findsWidgets);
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

    final custom = find.text('Range…').last;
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
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    expect(find.text('No matching scores'), findsOneWidget);
    // It shows as a removable chip at the top of the drawer too.
    expect(
      find.descendant(
        of: find.byType(FilterDrawer),
        matching: find.text('Created: Last 7 days'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a long list opens a searchable checklist', (tester) async {
    await _pump(tester);
    final chopin = sampleScores
        .where((s) => s.composer == 'Frédéric Chopin')
        .length;
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();

    // Ten composers: a summary row rather than chips.
    final drawer = find.byType(FilterDrawer);
    expect(
      find.descendant(of: drawer, matching: find.text('Frédéric Chopin')),
      findsNothing,
    );
    await tester.tap(
      find.descendant(of: drawer, matching: find.text('Any')).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: drawer, matching: find.byType(TextField)),
      'chop',
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: drawer, matching: find.text('J. S. Bach')),
      findsNothing,
    );
    await tester.tap(
      find.descendant(of: drawer, matching: find.text('Frédéric Chopin')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Show $chopin scores'), findsOneWidget);
  });

  testWidgets('Length offers a custom range on a slider', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();

    final range = find.text('Range…').first;
    await tester.scrollUntilVisible(
      range,
      200,
      scrollable: find
          .descendant(
            of: find.byType(FilterDrawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(range);
    await tester.pumpAndSettle();
    expect(find.byType(RangeSlider), findsOneWidget);

    // Tapping it again clears the range.
    await tester.tap(find.text('Range…').first);
    await tester.pumpAndSettle();
    expect(find.byType(RangeSlider), findsNothing);
  });

  testWidgets('a row ⋯ opens add to setlist', (tester) async {
    // Narrow: the plain menu, with no pages loading in it.
    await _pump(tester, width: 520);
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to setlist'));
    await tester.pumpAndSettle();
    expect(find.text('ADD TO SETLIST'), findsOneWidget);
  });

  testWidgets('a row ⋯ Edit details asks for that score', (tester) async {
    Score? edited;
    await _pump(tester, width: 520, onEditMetadata: (s) => edited = s);
    final first = tester.widget<ScoreListRow>(find.byType(ScoreListRow).first);
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit details'));
    await tester.pumpAndSettle();
    expect(edited?.id, first.score.id);
  });

  testWidgets('with room, a row menu is wide: its pages, Open and New window', (
    tester,
  ) async {
    (Score, int?)? opened;
    await _pump(tester, onNewWindow: (s, page) => opened = (s, page));
    final first = tester.widget<ScoreListRow>(find.byType(ScoreListRow).first);
    await tester.tap(find.byTooltip('More').first);
    // The page is still loading: no settling.
    await tester.pump();
    expect(find.byType(MenuPagePreview), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Preview'), findsNothing);
    final menu = tester.getRect(find.byType(ScoreRowMenu));
    expect(menu.width, RowMenu.wideWidth);
    // Further right than its button, out past the panel.
    final more = tester.getRect(find.byTooltip('More').first);
    expect(menu.right, greaterThan(more.right));
    expect(const Offset(0, 0) & const Size(1200, 700), _contains(menu));
    await tester.tap(find.text('Open in window'));
    expect(opened?.$1.id, first.score.id);
    expect(opened?.$2, 0);
  });

  testWidgets('in a short window, the narrow row menu stays on screen', (
    tester,
  ) async {
    await _pump(tester, width: 520, height: 360);
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    final menu = tester.getRect(find.byType(ScoreRowMenu));
    expect(const Offset(0, 0) & const Size(520, 360), _contains(menu));
    await tester.ensureVisible(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete').hitTestable(), findsOneWidget);
  });

  testWidgets('without room, a row menu is the narrow list', (tester) async {
    await _pump(tester, width: 520);
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    expect(find.byType(MenuPagePreview), findsNothing);
    expect(find.text('Open'), findsOneWidget);
    expect(tester.getRect(find.byType(ScoreRowMenu)).width, RowMenu.width);
    // No new tab or window given: no items for them.
    expect(find.text('Open in tab'), findsNothing);
    expect(find.text('Open in window'), findsNothing);
  });

  testWidgets('Show them lists just the added scores, till the chip goes', (
    tester,
  ) async {
    Library.shared = Library.sample();
    final added = Library.shared.visibleScores.take(2).toList();
    final asked = ScoreBrowse.openAsked.value;
    ScoreBrowse.showJustAdded(added);
    expect(ScoreBrowse.openAsked.value, asked + 1);
    await _pump(tester);
    expect(find.byType(ScoreListRow), findsNWidgets(2));
    expect(find.text('Just added'), findsOneWidget);
    await tester.tap(find.text('Just added'));
    await tester.pumpAndSettle();
    expect(find.text('Just added'), findsNothing);
    expect(tester.widgetList(find.byType(ScoreListRow)).length, greaterThan(2));
  });
}

Matcher _contains(Rect inner) => predicate<Rect>(
  (outer) =>
      outer.left <= inner.left &&
      outer.top <= inner.top &&
      outer.right >= inner.right &&
      outer.bottom >= inner.bottom,
  'contains $inner',
);
