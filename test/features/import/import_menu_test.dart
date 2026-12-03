import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/picker_services.dart';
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
  ValueChanged<CloudService>? onConnect,
  ValueChanged<CloudAccount>? onDisconnect,
  PickerServices picker = PickerServices.none,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: Center(
        child: ImportMenu(
          onSource: onSource ?? (_) {},
          onTemplate: onTemplate ?? (_) {},
          accounts: accounts,
          onAccount: onAccount,
          onConnect: onConnect,
          onDisconnect: onDisconnect,
          picker: picker,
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

  testWidgets('connects WebDAV; the other services are coming soon', (
    tester,
  ) async {
    final connected = <CloudService>[];
    await _pump(tester, onConnect: connected.add);
    await tester.tap(find.text('Connect a cloud service'));
    await tester.pump();

    for (final name in ['Google Drive', 'Dropbox', 'OneDrive']) {
      expect(find.text(name), findsOneWidget);
    }
    final soon = CloudService.values.where((s) => !s.available).length;
    expect(find.text('Coming soon'), findsNWidgets(soon));

    await tester.tap(find.text('Dropbox'));
    await tester.tap(find.text('WebDAV server'));
    expect(connected, [CloudService.webDav]);

    await tester.tap(find.text('Cloud'));
    await tester.pump();
    expect(find.text('From Files'), findsOneWidget);
  });

  testWidgets('shows connected accounts as sources, and disconnects them', (
    tester,
  ) async {
    const account = CloudAccount(
      service: CloudService.webDav,
      name: 'Band folder',
    );
    final opened = <CloudAccount>[];
    final dropped = <CloudAccount>[];
    await _pump(
      tester,
      accounts: [account],
      onAccount: opened.add,
      onDisconnect: dropped.add,
    );

    expect(find.text('Connect another service'), findsOneWidget);
    await tester.tap(find.text('Band folder'));
    expect(opened, [account]);

    await tester.tap(find.text('Manage'));
    await tester.pump();
    expect(find.text('CONNECTED'), findsOneWidget);
    await tester.tap(find.text('Disconnect'));
    expect(dropped, [account]);
  });

  testWidgets('lists what the file picker opens under Cloud', (tester) async {
    final picked = <ImportSource>[];
    await _pump(
      tester,
      onSource: picked.add,
      picker: const PickerServices({
        CloudService.googleDrive,
        CloudService.dropbox,
      }),
    );
    expect(find.text('PDF or images'), findsOneWidget);
    expect(find.text('via Files'), findsNWidgets(2));
    expect(find.text('Connect another service'), findsOneWidget);
    await tester.tap(find.text('Google Drive'));
    expect(picked, [ImportSource.files]);

    await tester.tap(find.text('Connect another service'));
    await tester.pump();
    expect(find.text('Use From Files'), findsNWidgets(2));
    expect(find.text('Coming soon'), findsNWidgets(2));
    await tester.tap(find.text('Dropbox'));
    expect(picked, [ImportSource.files, ImportSource.files]);
  });

  testWidgets('a connected account replaces its via Files row', (tester) async {
    await _pump(
      tester,
      accounts: const [
        CloudAccount(service: CloudService.dropbox, name: 'Band folder'),
      ],
      picker: const PickerServices({CloudService.dropbox}),
    );
    expect(find.text('Band folder'), findsOneWidget);
    expect(find.text('via Files'), findsNothing);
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
