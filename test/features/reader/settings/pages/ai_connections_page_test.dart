import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/app_settings_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('More › Advanced options › AI connections, then back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: AppSettingsCard(
                  onClose: () {},
                  onReaderSettings: () {},
                  onShowGuide: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('More'));
    await tester.pump();
    await tester.tap(find.text('Advanced options'));
    await tester.pump();
    await tester.tap(find.text('AI connections'));
    await tester.pump();

    await tester.tap(find.text('Generate connection code'));
    await tester.pump();
    expect(find.text('ENC-4F7K-92QD'), findsOneWidget);
    await tester.tap(find.text('Revoke'));
    await tester.pump();
    expect(AiConnections.shared.assistants, isEmpty);

    // Back goes to Advanced options, not the category.
    await tester.tap(find.text('Advanced options'));
    await tester.pump();
    expect(find.text('Page image cache'), findsOneWidget);
  });
}
