import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/import/other_apps/widgets/other_app_import_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showOtherAppImport(
              context,
              OtherAppBackup.placeholder(OtherApp.mobileSheets),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('reviews what the backup holds before importing', (tester) async {
    await _open(tester);

    expect(find.text('MOBILESHEETS BACKUP'), findsOneWidget);
    expect(find.text('Scores and their files'), findsOneWidget);
    expect(find.text('412'), findsOneWidget);
    expect(find.text('1,920'), findsOneWidget);
    expect(find.text('Audio files'), findsOneWidget);
    expect(find.textContaining('17 scores are already'), findsOneWidget);
    expect(find.text('Import 395 scores'), findsOneWidget);

    // Leaving the scores out drops the count and the duplicates note.
    await tester.tap(find.text('Scores and their files'));
    await tester.pump();
    expect(find.text('Import'), findsOneWidget);
    expect(find.textContaining('17 scores are already'), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Scores and their files'), findsNothing);
  });

  testWidgets('shows progress, then what was imported', (tester) async {
    await _open(tester);
    await tester.tap(find.text('Import 395 scores'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Importing scores…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('395 scores and 38 setlists imported'), findsOneWidget);
    expect(find.text('3 files were missing from the backup'), findsOneWidget);
    await tester.tap(find.text('Show in library'));
    await tester.pumpAndSettle();
    expect(find.text('Show in library'), findsNothing);
  });
}
