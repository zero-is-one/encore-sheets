import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget card) => MaterialApp(
  home: Scaffold(
    body: Stack(children: [Positioned.fill(child: card)]),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, Widget card) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(card));
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.tap(find.text(text).first);
    await tester.pump();
  }

  testWidgets('Create backup runs, then shows Just now', (tester) async {
    final toasts = <String>[];
    await pump(tester, BackupCard(onClose: () {}, onToast: toasts.add));
    expect(find.text('12 Nov 2026 · 1.1 GB'), findsOneWidget);

    await tapText(tester, 'Create backup');
    expect(find.text('Creating backup…'), findsOneWidget);

    await tester.pump(BackupCard.backupTime);
    await tester.pump();
    expect(find.text('Creating backup…'), findsNothing);
    expect(find.text('Just now · 1.1 GB'), findsOneWidget);
    expect(toasts, ['Backup created']);
  });

  testWidgets('snapshot Restore asks first', (tester) async {
    final toasts = <String>[];
    await pump(tester, BackupCard(onClose: () {}, onToast: toasts.add));
    await tapText(tester, 'Restore');
    expect(find.text('Restore the library to Today, 09:12?'), findsOneWidget);
    expect(toasts, isEmpty);
    await tapText(tester, 'Cancel');
    expect(find.text('Restore the library to Today, 09:12?'), findsNothing);
  });
}
