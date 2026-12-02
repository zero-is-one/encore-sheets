import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/templates.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  List<CloudAccount> accounts = const [],
  ValueChanged<ImportSource>? onSource,
  ValueChanged<ScoreTemplate>? onTemplate,
  ValueChanged<CloudAccount>? onAccount,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: Center(
        child: ImportMenu(
          onSource: onSource ?? (_) {},
          onTemplate: onTemplate ?? (_) {},
          accounts: accounts,
          onAccount: onAccount,
        ),
      ),
    ),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('offers this device, a cloud service and templates', (
    tester,
  ) async {
    final picked = <ImportSource>[];
    await _pump(tester, onSource: picked.add);

    expect(find.text('THIS DEVICE'), findsOneWidget);
    expect(find.text('Connect a cloud service'), findsOneWidget);
    expect(find.text('Manage'), findsNothing);
    expect(find.textContaining('catalog'), findsNothing);

    await tester.tap(find.text('From Files'));
    await tester.tap(find.text('Scan with camera'));
    expect(picked, [ImportSource.files, ImportSource.scan]);
  });

  testWidgets('lists the cloud services as coming soon', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Connect a cloud service'));
    await tester.pump();

    for (final name in ['Google Drive', 'Dropbox', 'OneDrive']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Coming soon'), findsNWidgets(CloudService.values.length));

    await tester.tap(find.text('Cloud'));
    await tester.pump();
    expect(find.text('From Files'), findsOneWidget);
  });

  testWidgets('shows connected accounts as sources', (tester) async {
    const account = CloudAccount(
      service: CloudService.dropbox,
      name: 'Band folder',
    );
    final opened = <CloudAccount>[];
    await _pump(tester, accounts: [account], onAccount: opened.add);

    expect(find.text('Connect another service'), findsOneWidget);
    await tester.tap(find.text('Band folder'));
    expect(opened, [account]);

    await tester.tap(find.text('Manage'));
    await tester.pump();
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('opens the blank templates in place', (tester) async {
    final picked = <ScoreTemplate>[];
    await _pump(tester, onTemplate: picked.add);
    await tester.tap(find.text('Start from a blank template'));
    await tester.pump();

    expect(find.text('Pick a blank score'), findsOneWidget);
    await tester.tap(find.text('Staff paper'));
    expect(picked, [ScoreTemplate.values.first]);
  });
}
