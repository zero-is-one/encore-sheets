import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('one view at a time: Reflow clears Half page', (tester) async {
    final o = DisplayOptions();
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DisplayViewTiles(
              options: o,
              onChanged: () => setState(() {}),
              onEditZones: () {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Half page'));
    await tester.pump();
    expect(o.halfPage, isTrue);
    expect(find.textContaining('amber tab'), findsOneWidget);
    await tester.tap(find.text('Reflow'));
    await tester.pump();
    expect(o.reflow, isTrue);
    expect(o.halfPage, isFalse);
    expect(find.textContaining('amber tab'), findsNothing);
    expect(find.text('Edit zones…'), findsOneWidget);
  });
}
