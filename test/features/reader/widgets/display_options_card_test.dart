import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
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

  setUp(DisplayModes.reset);

  /// The card as the reader shows it. [tall]: a single page runs past the
  /// screen (Fit width, sideways).
  Future<void> pumpCard(
    WidgetTester tester,
    DisplayOptions o, {
    bool tall = false,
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
              inSetlist: false,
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

  testWidgets('the card names the mode in use and why', (tester) async {
    await pumpCard(tester, DisplayOptions());
    expect(find.text('Display options'), findsOneWidget);
    expect(find.text('Portrait'), findsOneWidget);
    expect(find.text('Because the screen is portrait'), findsOneWidget);
    expect(find.text('Sepia'), findsNothing);
  });

  testWidgets('picking a mode pins it; Automatic unpins', (tester) async {
    await pumpCard(tester, DisplayOptions());
    await tester.tap(find.text('Portrait'));
    await tester.pumpAndSettle();
    expect(find.text('Follows the screen: Portrait now'), findsOneWidget);
    await tester.tap(find.text('Landscape').last);
    await tester.pumpAndSettle();
    expect(DisplayModes.pinned, DisplayModes.landscapeUid);
    expect(find.text('Picked by hand'), findsOneWidget);
    await tester.tap(find.text('Landscape'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();
    expect(DisplayModes.pinned, isNull);
    expect(find.text('Because the screen is portrait'), findsOneWidget);
  });

  testWidgets('Reflow offers zooms and auto-scroll', (tester) async {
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
    expect(find.text('AUTO-SCROLL'), findsOneWidget);
    await tester.tap(find.text('On'));
    await tester.pump();
    expect(o.reflowScroll, isTrue);
    expect(o.reflow, isTrue);
    expect(find.text('Scrolls on by itself'), findsOneWidget);
  });

  testWidgets('fit sets the options', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    expect(o.fit, FitMode.width);
    expect(find.text('Auto'), findsNothing);
    await tester.tap(find.text('Fit screen'));
    await tester.pump();
    expect(o.fit, FitMode.page);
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

  testWidgets('the step button picks the Scroll step', (tester) async {
    final o = DisplayOptions()..continuous = true;
    await pumpCard(tester, o);
    await tester.tap(find.text('Most · 70%'));
    await tester.pumpAndSettle();
    expect(find.text('Half the screen'), findsOneWidget);
    await tester.tap(find.text('Half the screen'));
    await tester.pumpAndSettle();
    expect(o.scrollStep, ScrollStep.half);
    expect(find.text('½ screen'), findsOneWidget);
  });

  testWidgets('Line by line turns split stops off', (tester) async {
    final o = DisplayOptions()
      ..scrollStep = ScrollStep.line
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
    final o = DisplayOptions()..twoUp = true;
    await pumpCard(tester, o);
    expect(find.text('Both pages fit the screen'), findsOneWidget);
    await tester.tap(find.text('Alternate sides'));
    await tester.pump();
    expect(o.advance, PageAdvance.alternate);
  });

  testWidgets('a tall page keeps whole-page turns, half stops at splits', (
    tester,
  ) async {
    final o = DisplayOptions()
      ..fit = FitMode.width
      ..halfTurns = true;
    await pumpCard(tester, o, tall: true);
    expect(find.text('Whole screen'), findsOneWidget);
    expect(find.text('Next page'), findsNothing);
    expect(find.textContaining('split line'), findsOneWidget);
  });
}
