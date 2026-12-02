import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_display.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/widgets/display_options_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(ScoreDisplays.byScore.clear);

  /// The card as the reader shows it. [tall]: a single page runs past the
  /// screen (Fit width, sideways). With a [score], it can override.
  Future<void> pumpCard(
    WidgetTester tester,
    DisplayOptions o, {
    bool tall = false,
    DisplayScore? score,
    Size size = const Size(1200, 2400),
  }) async {
    tester.view.physicalSize = size;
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
              score: score,
            ),
          ),
        ),
      ),
    );
  }

  double cardHeight(WidgetTester tester) =>
      tester.getSize(find.byType(FrostedPanel).first).height;

  test('every page starts with sample system zones', () {
    final zones = ScoreMarks.of(1).zonesOf(0);
    expect(zones, hasLength(5));
    expect(zones.first.top, lessThan(zones.last.top));
  });

  testWidgets('without a score the card edits the defaults only', (
    tester,
  ) async {
    await pumpCard(tester, DisplayOptions());
    expect(find.text('Display options'), findsOneWidget);
    expect(find.text('Override display options for this score'), findsNothing);
  });

  const score = (id: 7, title: 'Ave Maria');

  Future<void> override(WidgetTester tester) async {
    await tester.tap(find.text('Override display options for this score'));
    await tester.pumpAndSettle();
  }

  testWidgets('overriding brings the score’s own card, every row default', (
    tester,
  ) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, score: score);
    await override(tester);
    expect(find.text('THIS SCORE ONLY'), findsOneWidget);
    expect(find.text('Ave Maria'), findsOneWidget);
    expect(find.text('USES DEFAULT'), findsNWidgets(4));
    expect(find.text('Use default'), findsNothing);
  });

  testWidgets('a change marks its row and leaves the defaults alone', (
    tester,
  ) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, score: score);
    await override(tester);
    await tester.tap(find.text('Sepia').last);
    await tester.pumpAndSettle();
    expect(o.paper, Paper.white);
    expect(ScoreDisplays.byScore[7]!.values.paper, Paper.sepia);
    expect(find.text('CHANGED'), findsOneWidget);
    expect(find.text('USES DEFAULT'), findsNWidgets(3));
    expect(find.text('SET BY Ave Maria'), findsOneWidget);
    expect(find.text('Use default'), findsOneWidget);
  });

  testWidgets('tapping the card at the back brings it to the front', (
    tester,
  ) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, score: score);
    await override(tester);
    // The defaults sit at the back, their heading showing above the
    // score's card: a tap there brings them forward.
    await tester.tap(find.text('Display options'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(o.paper, Paper.white);
    // Now in front (last in the stack), the defaults take changes.
    await tester.tap(find.text('Sepia').last);
    await tester.pumpAndSettle();
    expect(o.paper, Paper.sepia);
    expect(ScoreDisplays.byScore[7]!.values.paper, Paper.white);
    // And a tap on the score's card brings it back.
    await tester.tap(find.text('THIS SCORE ONLY'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Night').last);
    await tester.pumpAndSettle();
    expect(o.paper, Paper.sepia);
    expect(ScoreDisplays.byScore[7]!.values.paper, Paper.night);
  });

  testWidgets('the last Use default goes back to the defaults', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, score: score);
    await override(tester);
    await tester.tap(find.text('Sepia').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use default'));
    await tester.pumpAndSettle();
    expect(ScoreDisplays.byScore, isEmpty);
    expect(find.text('THIS SCORE ONLY'), findsNothing);
  });

  testWidgets('a score with its own options opens on its own card', (
    tester,
  ) async {
    final o = DisplayOptions();
    ScoreDisplays.start(7, o)
      ..values.twoUp = true
      ..changed(o);
    await pumpCard(tester, o, score: score, size: const Size(800, 1200));
    expect(find.text('THIS SCORE ONLY'), findsOneWidget);
    expect(find.text('CHANGED'), findsOneWidget);
    await tester.tap(find.text('Go back to the default display options'));
    await tester.pumpAndSettle();
    expect(ScoreDisplays.byScore, isEmpty);
    expect(o.twoUp, isFalse);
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
