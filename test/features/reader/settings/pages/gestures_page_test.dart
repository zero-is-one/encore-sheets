import 'package:encore_sheets/features/reader/settings/pages/gestures_page.dart';
import 'package:encore_sheets/features/reader/settings/pages/zone_diagram.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('tapping the centre zone does not move the rows below', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: GesturesPage())),
      ),
    );
    final row = find.text('Tap zones turn pages');
    final before = tester.getTopLeft(row).dy;

    await tester.tapAt(tester.getCenter(find.byType(ZoneDiagram)));
    await tester.pump();
    expect(
      find.textContaining('The centre always shows').hitTestable(),
      findsOneWidget,
    );
    expect(tester.getTopLeft(row).dy, before);
  });
}
