import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_options_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('every page starts with sample system zones', () {
    final zones = ScoreMarks.of(1).zonesOf(0);
    expect(zones, hasLength(5));
    expect(zones.first.top, lessThan(zones.last.top));
  });

  testWidgets('Reflow systems shows Edit zones when on', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final o = DisplayOptions();
    var editing = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DisplayOptionsCard(
              title: 'Minuet',
              options: o,
              onChanged: () => setState(() {}),
              onClose: () {},
              onSettings: () {},
              onAutoscroll: () {},
              onEditZones: () => editing = true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Edit zones…'), findsNothing);
    await tester.tap(find.text('Reflow systems'));
    await tester.pump();
    expect(o.reflow, isTrue);
    await tester.tap(find.text('Edit zones…'));
    expect(editing, isTrue);
  });
}
