import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/app_settings_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Display has the reader control switches', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final p = ReaderPrefs.shared;
    final before = p.alwaysShowSeek;
    addTearDown(() => p.alwaysShowSeek = before);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: AppSettingsCard(onClose: () {}, onShowGuide: () {}),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Display'));
    await tester.pump();
    expect(find.text('Controls'), findsNothing);
    expect(find.text('Auto-hide controls on open'), findsOneWidget);
    expect(find.text('Show page number on turn'), findsOneWidget);
    await tester.tap(find.text('Always show seek bar'));
    await tester.pump();
    expect(p.alwaysShowSeek, !before);
  });
}
