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

  /// The card as the reader shows it; [landscape] decides whether Two pages
  /// are side by side, and Width or Auto make pages scroll.
  Future<void> pumpCard(
    WidgetTester tester,
    DisplayOptions o, {
    bool landscape = false,
    VoidCallback? onEditZones,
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
              twoUp: o.twoUp && landscape,
              scrollMode:
                  o.reflow ||
                  o.continuous ||
                  !(o.twoUp && landscape) &&
                      (o.fit == FitMode.width ||
                          o.fit == FitMode.best && landscape),
              onChanged: () => setState(() {}),
              onClose: () {},
              onEditZones: onEditZones ?? () {},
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

  testWidgets('the card is for all scores, with no per-score switch', (
    tester,
  ) async {
    await pumpCard(tester, DisplayOptions());
    expect(find.text('All scores'), findsOneWidget);
    expect(find.text('Remember for this score'), findsNothing);
  });

  testWidgets('Reflow says how it fits and links to its zones', (
    tester,
  ) async {
    final o = DisplayOptions();
    var editing = false;
    await pumpCard(tester, o, onEditZones: () => editing = true);
    expect(find.text('Edit zones…'), findsNothing);
    await tester.tap(find.text('Reflow'));
    await tester.pump();
    expect(o.reflow, isTrue);
    expect(find.text('Each line fills the width'), findsOneWidget);
    expect(find.text('Turns a screen at a time'), findsOneWidget);
    await tester.tap(find.text('Edit zones…'));
    expect(editing, isTrue);
  });

  testWidgets('fit and paper set the options', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    expect(find.text('Width in landscape, page in portrait'), findsOneWidget);
    await tester.tap(find.text('Width'));
    await tester.tap(find.text('Sepia'));
    await tester.pump();
    expect(o.fit, FitMode.width);
    expect(o.paper, Paper.sepia);
  });

  testWidgets('a fit set in Settings lights no segment and is named', (
    tester,
  ) async {
    await pumpCard(tester, DisplayOptions()..fit = FitMode.height);
    expect(find.text('Set in Settings: Height'), findsOneWidget);
  });

  testWidgets('every view keeps the card the same height', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o, landscape: true);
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
    expect(find.text('Whole page'), findsOneWidget);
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
    await pumpCard(tester, o, landscape: true);
    expect(find.text('Both pages fit the screen'), findsOneWidget);
    await tester.tap(find.text('Alternate sides'));
    await tester.pump();
    expect(g.advance, PageAdvance.alternate);
  });

  testWidgets('two pages in portrait fit like one page', (tester) async {
    await pumpCard(tester, DisplayOptions()..twoUp = true..fit = FitMode.page);
    expect(find.text('Two pages side by side in landscape.'), findsOneWidget);
    expect(find.text('Whole page'), findsOneWidget);
  });
}
