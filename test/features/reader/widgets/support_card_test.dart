import 'package:encore_sheets/features/reader/widgets/support_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Touch gestures shows the gesture guide again', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var shown = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SupportCard(onClose: () {}, onGestures: () => shown++),
        ),
      ),
    );

    await tester.tap(find.text('Touch gestures'));
    expect(shown, 1);
  });

  testWidgets('no Touch gestures row without a guide to show', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(home: Scaffold(body: SupportCard(onClose: () {}))),
    );

    expect(find.text('Touch gestures'), findsNothing);
  });
}
