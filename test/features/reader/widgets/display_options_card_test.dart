import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/widgets/display_options_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// The card as the reader shows it. [tall]: a single page runs past the
  /// screen (Fit width, sideways).
  Future<void> pumpCard(
    WidgetTester tester,
    DisplayOptions o, {
    bool tall = false,
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DisplayOptionsCard(
              options: o,
              runsOn: o.continuous || tall,
              onChanged: () => setState(() {}),
              onClose: () {},
            ),
          ),
        ),
      ),
    );
  }

  double cardHeight(WidgetTester tester) =>
      tester.getSize(find.byType(DisplayOptionsCard)).height;

  test('every page starts with sample system zones', () {
    final zones = ScoreMarks.of(1).zonesOf(0);
    expect(zones, hasLength(5));
    expect(zones.first.top, lessThan(zones.last.top));
  });

  testWidgets('the card is titled Display options, no per-score switch', (
    tester,
  ) async {
    await pumpCard(tester, DisplayOptions());
    expect(find.text('Display options'), findsOneWidget);
    expect(find.text('All scores'), findsNothing);
    expect(find.text('Remember for this score'), findsNothing);
  });

  testWidgets('Reflow offers zooms and Page or Scroll', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    await tester.tap(find.text('Reflow'));
    await tester.pump();
    expect(o.reflow, isTrue);
    expect(o.reflowFrom, ViewMode.pages);
    expect(find.text('ZOOM'), findsOneWidget);
    expect(find.text('1.5×'), findsOneWidget);
    await tester.tap(find.text('2×'));
    await tester.pump();
    expect(o.reflowZoom, 2);
    expect(find.text('Half a screen at a time'), findsOneWidget);
    await tester.tap(find.text('Scroll').last);
    await tester.pump();
    expect(o.reflowScroll, isTrue);
    expect(o.reflow, isTrue);
    expect(find.text('Scrolls on by itself'), findsOneWidget);
  });

  testWidgets('fit and paper set the options', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    expect(o.fit, FitMode.width);
    expect(find.text('Auto'), findsNothing);
    await tester.tap(find.text('Fit screen'));
    await tester.tap(find.text('Sepia'));
    await tester.pump();
    expect(o.fit, FitMode.page);
    expect(o.paper, Paper.sepia);
  });

  testWidgets('every view keeps the card the same height', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    final height = cardHeight(tester);
    for (final view in ['Two pages', 'Scroll', 'Reflow', 'Pages']) {
      await tester.tap(find.text(view));
      await tester.pump();
      expect(cardHeight(tester), height, reason: view);
    }
  });

  testWidgets('Turn by half page on a page that fits the screen', (
    tester,
  ) async {
    final o = DisplayOptions()..fit = FitMode.page;
    await pumpCard(tester, o);
    expect(find.text('Next page'), findsOneWidget);
    await tester.tap(find.text('Half page'));
    await tester.pump();
    expect(o.halfTurns, isTrue);
    expect(find.text('Drag the amber tab to move the split'), findsOneWidget);
  });

  testWidgets('scrolling pages turn by screen or stop at split lines', (
    tester,
  ) async {
    final o = DisplayOptions()..halfTurns = true;
    await pumpCard(tester, o);
    await tester.tap(find.text('Scroll'));
    await tester.pump();
    expect(find.text('Whole screen'), findsOneWidget);
    expect(find.text('Pages fill the width'), findsOneWidget);
    expect(find.textContaining('split line'), findsOneWidget);
  });

  testWidgets('two pages side by side choose how far a turn moves', (
    tester,
  ) async {
    final g = GeneralSettings.shared;
    addTearDown(() => g.advance = PageAdvance.visible);
    final o = DisplayOptions()..twoUp = true;
    await pumpCard(tester, o);
    expect(find.text('Both pages fit the screen'), findsOneWidget);
    await tester.tap(find.text('Alternate sides'));
    await tester.pump();
    expect(g.advance, PageAdvance.alternate);
  });

  testWidgets('a tall page keeps whole-page turns, half stops at splits', (
    tester,
  ) async {
    final o = DisplayOptions()
      ..fit = FitMode.width
      ..halfTurns = true;
    await pumpCard(tester, o, tall: true);
    expect(find.text('Next page'), findsOneWidget);
    expect(find.text('Whole screen'), findsNothing);
    expect(find.textContaining('split line'), findsOneWidget);
  });
}
