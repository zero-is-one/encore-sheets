import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('autoscroll section: speed label, next-piece switch, start', (
    tester,
  ) async {
    final o = DisplayOptions();
    var toggled = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AutoscrollSection(
              options: o,
              onChanged: () => setState(() {}),
              onToggle: () => toggled++,
            ),
          ),
        ),
      ),
    );
    expect(find.text('18 s / screen'), findsOneWidget);
    await tester.tap(find.text('Continue to next setlist piece'));
    await tester.pump();
    expect(o.scrollNext, isFalse);
    await tester.tap(find.text('Start scrolling'));
    expect(toggled, 1);
  });
}
