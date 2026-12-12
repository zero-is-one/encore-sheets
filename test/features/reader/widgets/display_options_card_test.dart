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
    expect(find.text('All scores'), findsNothing);
  });

  const score = (id: 7, title: 'Ave Maria');

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  /// Picks the score's side and gives it options of its own.
  Future<void> turnOn(WidgetTester tester) async {
    await tapText(tester, 'Ave Maria');
    await tapText(tester, 'Give Ave Maria its own options');
  }

  testWidgets('the card opens on All scores for a score using them', (
    tester,
  ) async {
    await pumpCard(tester, DisplayOptions(), score: score);
    expect(find.text('All scores'), findsOneWidget);
    expect(find.text('Uses All scores'), findsOneWidget);
    expect(
      find.text('Changes here reach every score that doesn’t set its own.'),
      findsOneWidget,
    );
    expect(find.text('ALL SCORES'), findsNothing);
  });

  testWidgets('the score’s side stays locked on the defaults until on', (
    tester,
  ) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, score: score);
    await tapText(tester, 'Ave Maria');
    expect(find.text('Ave Maria uses All scores for everything.'), findsOne);
    expect(find.text('ALL SCORES'), findsNWidgets(4));
    await tester.tap(find.text('Sepia').last, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(o.paper, Paper.white);
    expect(ScoreDisplays.byScore, isEmpty);
  });

  testWidgets('turning it on unlocks the rows, every row All scores', (
    tester,
  ) async {
    await pumpCard(tester, DisplayOptions(), score: score);
    await turnOn(tester);
    expect(ScoreDisplays.byScore[7], isNotNull);
    expect(find.text('Ave Maria has its own options'), findsOneWidget);
    expect(find.text('Just this score'), findsOneWidget);
    expect(find.text('Change any row to set it for Ave Maria only.'), findsOne);
    expect(find.text('ALL SCORES'), findsNWidgets(4));
    expect(find.text('Use default'), findsNothing);
  });

  testWidgets('a change marks its row and leaves the defaults alone', (
    tester,
  ) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, score: score);
    await turnOn(tester);
    await tapText(tester, 'Sepia');
    expect(o.paper, Paper.white);
    expect(ScoreDisplays.byScore[7]!.values.paper, Paper.sepia);
    expect(find.text('THIS SCORE'), findsOneWidget);
    expect(find.text('ALL SCORES'), findsNWidgets(3));
    expect(find.text('Use default'), findsOneWidget);
    expect(
      find.text('Follows All scores, except 1 setting of its own.'),
      findsOneWidget,
    );
    expect(find.text('1'), findsOneWidget);
    // On All scores, the row says the score sets it, and changes go to
    // the defaults.
    await tapText(tester, 'All scores');
    expect(find.text('SET BY Ave Maria'), findsOneWidget);
    await tapText(tester, 'Night');
    expect(o.paper, Paper.night);
    expect(ScoreDisplays.byScore[7]!.values.paper, Paper.sepia);
  });

  testWidgets('defaults changed on All scores reach the rows that follow', (
    tester,
  ) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, score: score);
    await turnOn(tester);
    await tapText(tester, 'All scores');
    await tapText(tester, 'Night');
    await tapText(tester, 'Ave Maria');
    expect(ScoreDisplays.byScore[7]!.values.paper, Paper.night);
    expect(find.text('THIS SCORE'), findsNothing);
  });

  testWidgets('Use default keeps it on; closing with nothing drops it', (
    tester,
  ) async {
    await pumpCard(tester, DisplayOptions(), score: score);
    await turnOn(tester);
    await tapText(tester, 'Sepia');
    await tapText(tester, 'Use default');
    expect(ScoreDisplays.byScore[7]!.parts, isEmpty);
    expect(find.text('Ave Maria has its own options'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(ScoreDisplays.byScore, isEmpty);
  });

  testWidgets('a score with its own options opens on its side; off drops it', (
    tester,
  ) async {
    final o = DisplayOptions();
    ScoreDisplays.start(7, o)
      ..values.twoUp = true
      ..changed(o);
    await pumpCard(tester, o, score: score, size: const Size(800, 1200));
    expect(find.text('THIS SCORE'), findsOneWidget);
    await tapText(tester, 'Ave Maria has its own options');
    expect(ScoreDisplays.byScore, isEmpty);
    expect(o.twoUp, isFalse);
    expect(find.text('Ave Maria uses All scores for everything.'), findsOne);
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
    expect(o.turnBy, TurnBy.half);
    expect(
      find.text('Splits each page 50/50, ignoring split lines'),
      findsOneWidget,
    );
    await tester.tap(find.text('Page splits'));
    await tester.pump();
    expect(o.turnBy, TurnBy.splits);
    expect(find.text('Drag the amber tab to move the split'), findsOneWidget);
    await tester.tap(find.text('Next page'));
    await tester.pump();
    expect(o.turnBy, TurnBy.page);
  });

  testWidgets('scrolling pages show the Scroll step and split stops', (
    tester,
  ) async {
    final o = DisplayOptions()..halfTurns = true;
    await pumpCard(tester, o);
    await tester.tap(find.text('Scroll'));
    await tester.pump();
    expect(find.text('Most · 70%'), findsOneWidget);
    expect(find.text('Pages fill the width'), findsOneWidget);
    expect(find.textContaining('split line'), findsOneWidget);
    await tester.tap(find.text('Stop at splits'));
    await tester.pump();
    expect(o.halfTurns, isFalse);
    expect(find.textContaining('split line'), findsNothing);
  });

  testWidgets('the step button picks the Scroll step for every score', (
    tester,
  ) async {
    final g = GeneralSettings.shared;
    addTearDown(() => g.scrollStep = ScrollStep.most);
    final o = DisplayOptions()..continuous = true;
    await pumpCard(tester, o);
    await tester.tap(find.text('Most · 70%'));
    await tester.pumpAndSettle();
    expect(find.text('Half the screen'), findsOneWidget);
    await tester.tap(find.text('Half the screen'));
    await tester.pumpAndSettle();
    expect(g.scrollStep, ScrollStep.half);
    expect(find.text('½ screen'), findsOneWidget);
  });

  testWidgets('Line by line turns split stops off', (tester) async {
    final g = GeneralSettings.shared;
    addTearDown(() => g.scrollStep = ScrollStep.most);
    g.scrollStep = ScrollStep.line;
    final o = DisplayOptions()
      ..continuous = true
      ..halfTurns = true;
    await pumpCard(tester, o);
    expect(find.text('Line by line ignores split lines'), findsOneWidget);
    await tester.tap(find.text('Stop at splits'), warnIfMissed: false);
    await tester.pump();
    expect(o.halfTurns, isTrue);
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
