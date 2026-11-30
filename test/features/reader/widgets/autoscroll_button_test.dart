import 'package:encore_sheets/features/reader/widgets/autoscroll_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, {required bool open}) =>
      tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: Center(
              child: AutoscrollButton(
                paged: true,
                running: false,
                open: open,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

  testWidgets('opens the play card when closed', (tester) async {
    await pump(tester, open: false);
    expect(find.byTooltip('Auto-turn and perform'), findsOneWidget);
  });

  testWidgets('becomes Close while the card is open', (tester) async {
    await pump(tester, open: true);
    expect(find.byTooltip('Close'), findsOneWidget);
  });
}
