import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_options_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pumpCard(
    WidgetTester tester,
    DisplayOptions o, {
    VoidCallback? onEditZones,
    VoidCallback? onApplyAll,
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DisplayOptionsCard(
              title: 'Minuet',
              options: o,
              onChanged: () => setState(() {}),
              onClose: () {},
              onEditZones: onEditZones ?? () {},
              onApplyAll: onApplyAll ?? () {},
            ),
          ),
        ),
      ),
    );
  }

  test('every page starts with sample system zones', () {
    final zones = ScoreMarks.of(1).zonesOf(0);
    expect(zones, hasLength(5));
    expect(zones.first.top, lessThan(zones.last.top));
  });

  testWidgets('Reflow tile shows Edit zones when on', (tester) async {
    final o = DisplayOptions();
    var editing = false;
    await pumpCard(tester, o, onEditZones: () => editing = true);
    expect(find.text('Edit zones…'), findsNothing);
    await tester.tap(find.text('Reflow'));
    await tester.pump();
    expect(o.reflow, isTrue);
    await tester.tap(find.text('Edit zones…'));
    expect(editing, isTrue);
  });

  testWidgets('Remember row keeps the options for the score', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    await tester.tap(find.text('Remember for this score'));
    await tester.pump();
    expect(o.remember, isTrue);
  });

  testWidgets('fit and paper set the options', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    await tester.tap(find.text('Width'));
    await tester.tap(find.text('Sepia'));
    await tester.pump();
    expect(o.fit, FitMode.width);
    expect(o.paper, Paper.sepia);
  });

  testWidgets('Fit shows only for the Pages view', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    expect(find.text('FIT'), findsOneWidget);
    await tester.tap(find.text('Two pages'));
    await tester.pump();
    expect(o.twoUp, isTrue);
    expect(find.text('FIT'), findsNothing);
  });

  testWidgets('shared reader preferences are not on the card', (tester) async {
    await pumpCard(tester, DisplayOptions());
    expect(find.text('ALL SCORES'), findsNothing);
    expect(find.text('Swipe to turn'), findsNothing);
  });

  testWidgets('Half-page turns show for scrolling fits', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    expect(find.text('Half-page turns'), findsOneWidget); // Best
    await tester.tap(find.text('Stretch'));
    await tester.pump();
    expect(o.fit, FitMode.stretch);
    expect(find.text('Half-page turns'), findsNothing);
    await tester.tap(find.text('Width'));
    await tester.pump();
    await tester.tap(find.text('Half-page turns'));
    await tester.pump();
    expect(o.halfTurns, isTrue);
  });

  testWidgets('All scores asks before applying', (tester) async {
    var applied = false;
    await pumpCard(tester, DisplayOptions(), onApplyAll: () => applied = true);
    expect(find.text('This setlist'), findsNothing);
    await tester.tap(find.text('All scores'));
    await tester.pump();
    expect(applied, isFalse);
    await tester.tap(find.text('Apply'));
    await tester.pump();
    expect(applied, isTrue);
  });
}
