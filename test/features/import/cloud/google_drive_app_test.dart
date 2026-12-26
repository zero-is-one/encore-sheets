import 'package:encore_sheets/features/import/import_actions.dart';
import 'package:encore_sheets/features/import/widgets/import_options_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('says how many files the Drive app couldn’t give, and goes on '
      'with the rest', (tester) async {
    const channel = MethodChannel('encore/google_drive_app');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {
        'files': ['drive_pick/0/Minuet.pdf'],
        'failed': 2,
      },
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => importFromGoogleDriveApp(context),
            child: const Text('pick'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('pick'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('2 files couldn’t be read'), findsOneWidget);
    expect(find.byType(ImportOptionsForm), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
  });
}
