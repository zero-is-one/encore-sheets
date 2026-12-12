import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/google/google_drive_app.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/import/templates.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  List<CloudAccount> accounts = const [],
  bool offline = false,
  ValueChanged<ImportSource>? onSource,
  ValueChanged<ScoreTemplate>? onTemplate,
  ValueChanged<CloudAccount>? onAccount,
  ValueChanged<CloudService>? onConnect,
  ValueChanged<CloudAccount>? onDisconnect,
  ValueChanged<CloudAccount>? onReconnect,
  VoidCallback? onPickGoogle,
  ValueChanged<OtherApp>? onOtherApp,
  VoidCallback? onImslp,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: ImportMenu(
            onSource: onSource ?? (_) {},
            onTemplate: onTemplate ?? (_) {},
            accounts: accounts,
            offline: offline,
            onAccount: onAccount,
            onConnect: onConnect,
            onDisconnect: onDisconnect,
            onReconnect: onReconnect,
            onPickGoogle: onPickGoogle,
            onOtherApp: onOtherApp,
            onImslp: onImslp,
          ),
        ),
      ),
    ),
  ),
);

/// Runs [body] as if on [platform], with iCloud for Windows' folder
/// [iCloudFolder] ('' : none).
Future<void> _on(
  TargetPlatform platform,
  Future<void> Function() body, {
  String iCloudFolder = '',
}) async {
  debugDefaultTargetPlatformOverride = platform;
  CloudService.debugICloudFolder = iCloudFolder;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
    CloudService.debugICloudFolder = null;
  }
}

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

  testWidgets('lists only the services this build can connect, with hints', (
    tester,
  ) async {
    // Tests are built without client ids: no Google, Dropbox or OneDrive.
    final connected = <CloudService>[];
    await _pump(tester, onConnect: connected.add);
    await tester.tap(find.text('Connect a cloud service'));
    await tester.pump();

    for (final name in [
      'Google Drive',
      'Dropbox',
      'OneDrive',
      'iCloud Drive',
    ]) {
      expect(find.text(name), findsNothing);
    }
    expect(find.text('Coming soon'), findsNothing);
    expect(find.text('Your server’s address, then sign in'), findsOneWidget);
    expect(find.text('Address, user name and password'), findsOneWidget);

    await tester.tap(find.text('Nextcloud'));
    await tester.tap(find.text('Other WebDAV server'));
    expect(connected, [CloudService.nextcloud, CloudService.webDav]);

    await tester.tap(find.text('Cloud'));
    await tester.pump();
    expect(find.text('From Files'), findsOneWidget);
  });

  testWidgets('iCloud Drive is a source from the start on iPad and Mac', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      await _on(platform, () async {
        // A fresh menu per platform (not the last run's cloud list).
        await tester.pumpWidget(const SizedBox());
        final picked = <ImportSource>[];
        final connected = <CloudService>[];
        await _pump(tester, onSource: picked.add, onConnect: connected.add);

        expect(find.text('Opens the file picker'), findsOneWidget);
        await tester.tap(find.text('iCloud Drive'));
        await tester.tap(find.text('Connect a cloud service'));
        await tester.pump();
        expect(find.text('Opens the file picker · no sign-in'), findsOneWidget);
        await tester.tap(find.text('iCloud Drive'));
        expect(picked, [ImportSource.iCloud, ImportSource.iCloud]);
        expect(connected, isEmpty);
      });
    }
  });

  testWidgets('Android: Google Drive opens the Drive app’s picker; no iCloud', (
    tester,
  ) async {
    await _on(TargetPlatform.android, () async {
      GoogleDriveApp.installed.value = true;
      addTearDown(() => GoogleDriveApp.installed.value = false);
      final picked = <ImportSource>[];
      await _pump(tester, onSource: picked.add);
      expect(find.text('iCloud Drive'), findsNothing);
      expect(find.text('Opens the file picker'), findsOneWidget);
      await tester.tap(find.text('Google Drive'));
      expect(picked, [ImportSource.googleDrive]);

      await tester.tap(find.text('Connect a cloud service'));
      await tester.pump();
      expect(find.text('iCloud Drive'), findsNothing);
    });
  });

  testWidgets('Android without the Drive app: no Google Drive row', (
    tester,
  ) async {
    await _on(TargetPlatform.android, () async {
      GoogleDriveApp.installed.value = false;
      await _pump(tester);
      expect(find.text('Google Drive'), findsNothing);
      expect(find.text('Opens the file picker'), findsNothing);
    });
  });

  testWidgets('Google Drive is not a file picker source off Android', (
    tester,
  ) async {
    for (final platform in [
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
    ]) {
      await _on(platform, () async {
        await tester.pumpWidget(const SizedBox());
        await _pump(tester);
        expect(find.text('Google Drive'), findsNothing);
      });
    }
  });

  testWidgets('iCloud Drive shows on Windows only with iCloud for Windows', (
    tester,
  ) async {
    await _on(TargetPlatform.windows, () async {
      await _pump(tester);
      expect(find.text('iCloud Drive'), findsNothing);
    });
    await _on(
      TargetPlatform.windows,
      iCloudFolder: r'C:\Users\a\iCloudDrive',
      () async {
        final picked = <ImportSource>[];
        await _pump(tester, onSource: picked.add);
        await tester.tap(find.text('iCloud Drive'));
        expect(picked, [ImportSource.iCloud]);
      },
    );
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

  testWidgets('a signed-out account signs in again instead of opening', (
    tester,
  ) async {
    const account = CloudAccount(
      id: 'a1',
      service: CloudService.nextcloud,
      name: 'Anna (cloud.example.com)',
      signedOut: true,
    );
    final opened = <CloudAccount>[];
    final again = <CloudAccount>[];
    await _pump(
      tester,
      accounts: [account],
      onAccount: opened.add,
      onReconnect: again.add,
    );

    expect(find.text('Signed out · tap to sign in'), findsOneWidget);
    expect(find.text('Anna (cloud.example.com)'), findsNothing);
    await tester.tap(find.text('Nextcloud'));
    await tester.tap(find.text('Sign in'));
    expect(again, [account, account]);
    expect(opened, isEmpty);
  });

  testWidgets('offline: accounts are dimmed and nothing can connect', (
    tester,
  ) async {
    const account = CloudAccount(
      service: CloudService.webDav,
      name: 'Band folder',
    );
    final opened = <CloudAccount>[];
    await _pump(
      tester,
      accounts: [account],
      offline: true,
      onAccount: opened.add,
    );

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Manage'), findsNothing);
    await tester.tap(find.text('Band folder'));
    await tester.tap(find.text('Connect another service'));
    await tester.pump();
    expect(opened, isEmpty);
    expect(find.text('CONNECTED'), findsNothing);
    // This device still works.
    expect(find.text('From Files'), findsOneWidget);
  });

  testWidgets('explains Google Drive’s access, with a way to pick more', (
    tester,
  ) async {
    const account = CloudAccount(
      service: CloudService.googleDrive,
      name: 'band.library@gmail.com',
    );
    var picks = 0;
    await _pump(tester, accounts: [account], onPickGoogle: () => picks++);
    await tester.tap(find.text('Manage'));
    await tester.pump();

    expect(
      find.text(
        'Encore Sheets sees only the files and folders you pick for it.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Pick more…'));
    expect(picks, 1);
  });

  testWidgets('opens the blank templates in place', (tester) async {
    final picked = <ScoreTemplate>[];
    await _pump(tester, onTemplate: picked.add);
    await tester.tap(find.text('Templates…'));
    await tester.pump();

    expect(find.text('Pick a blank score'), findsOneWidget);
    await tester.tap(find.text('Staff paper'));
    expect(picked, [ScoreTemplate.values.first]);
  });

  testWidgets('the shelf sits beside the list on a wide screen', (
    tester,
  ) async {
    final apps = <OtherApp>[];
    await _pump(tester, onOtherApp: apps.add);

    expect(find.text('ALSO'), findsOneWidget);
    expect(find.textContaining('Moving from another app?'), findsOneWidget);
    final shelf = tester.getTopLeft(find.text('ALSO'));
    final list = tester.getTopLeft(find.text('THIS DEVICE'));
    expect(shelf.dx, greaterThan(list.dx));

    await tester.tap(find.text('forScore'));
    await tester.tap(find.text('MobileSheets'));
    expect(apps, [OtherApp.forScore, OtherApp.mobileSheets]);
  });

  testWidgets('the shelf drops under the list on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, onOtherApp: (_) {});

    final shelf = tester.getTopLeft(find.text('ALSO'));
    final list = tester.getTopLeft(find.text('THIS DEVICE'));
    expect(shelf.dy, greaterThan(list.dy));
    expect(find.textContaining('Moving from another app?'), findsNothing);
    expect(find.text('forScore'), findsOneWidget);
  });

  testWidgets('the shelf opens IMSLP, dimmed while offline', (tester) async {
    var opened = 0;
    await _pump(tester, onImslp: () => opened++);
    expect(
      find.textContaining('free scores', findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.textContaining('IMSLP', findRichText: true));
    expect(opened, 1);

    await _pump(tester, offline: true, onImslp: () => opened++);
    await tester.tap(find.textContaining('IMSLP', findRichText: true));
    expect(opened, 1);
  });
}
