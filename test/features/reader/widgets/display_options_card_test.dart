import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_options_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pumpCard(
    WidgetTester tester,
    DisplayOptions o, {
    VoidCallback? onEditZones,
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DisplayOptionsCard(
              title: 'Minuet',
              options: o,
              prefs: ReaderPrefs(),
              onChanged: () => setState(() {}),
              onClose: () {},
              onSettings: () {},
              onAutoscroll: () {},
              onEditZones: onEditZones ?? () {},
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

  testWidgets('Remember chip keeps the options for the score', (tester) async {
    final o = DisplayOptions();
    await pumpCard(tester, o);
    await tester.tap(find.text('Remember'));
    await tester.pump();
    expect(o.remember, isTrue);
    expect(find.text('Remembered'), findsOneWidget);
  });
}
