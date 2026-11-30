import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('tiles toggle Perform and Half page, and start scrolling', (
    tester,
  ) async {
    final o = DisplayOptions();
    var toggled = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DisplayQuickTiles(
              options: o,
              onChanged: () => setState(() {}),
              onAutoscroll: () => toggled++,
              onEditZones: () {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Perform'));
    await tester.pump();
    expect(o.performing, isTrue);
    await tester.tap(find.text('Half page'));
    await tester.pump();
    expect(o.halfPage, isTrue);
    expect(find.textContaining('amber tab'), findsOneWidget);
    await tester.tap(find.text('Auto-scroll'));
    expect(toggled, 1);
  });
}
