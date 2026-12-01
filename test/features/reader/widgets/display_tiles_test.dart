import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('one view at a time: Reflow clears Scroll', (tester) async {
    final o = DisplayOptions();
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) =>
                DisplayViewTiles(options: o, onChanged: () => setState(() {})),
          ),
        ),
      ),
    );
    expect(find.text('Half page'), findsNothing);
    await tester.tap(find.text('Scroll'));
    await tester.pump();
    expect(o.continuous, isTrue);
    await tester.tap(find.text('Reflow'));
    await tester.pump();
    expect(o.reflow, isTrue);
    expect(o.continuous, isFalse);
  });
}
