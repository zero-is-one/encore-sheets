import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/google/google_drive_app.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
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
  VoidCallback? onBlankPaper,
  ValueChanged<CloudAccount>? onAccount,
  VoidCallback? onConnectCloud,
  VoidCallback? onManageCloud,
  ValueChanged<CloudAccount>? onReconnect,
  ValueChanged<OtherApp>? onOtherApp,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: ImportMenu(
            onSource: onSource ?? (_) {},
            onBlankPaper: onBlankPaper ?? () {},
            accounts: accounts,
            offline: offline,
            onAccount: onAccount,
            onConnectCloud: onConnectCloud,
            onManageCloud: onManageCloud,
            onReconnect: onReconnect,
            onOtherApp: onOtherApp,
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

  testWidgets('offers this device and a cloud service', (tester) async {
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

  testWidgets('iCloud Drive is a source from the start on iPad and Mac', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      await _on(platform, () async {
        // A fresh menu per platform (not the last run's cloud list).
        await tester.pumpWidget(const SizedBox());
        final picked = <ImportSource>[];
        await _pump(tester, onSource: picked.add);

        expect(find.text('Via the file picker'), findsOneWidget);
        await tester.tap(find.text('iCloud Drive'));
        expect(picked, [ImportSource.iCloud]);
      });
    }
  });

  testWidgets('Android: Google Drive opens the file picker; no iCloud', (
    tester,
  ) async {
    await _on(TargetPlatform.android, () async {
      GoogleDriveApp.installed.value = true;
      addTearDown(() => GoogleDriveApp.installed.value = false);
      final picked = <ImportSource>[];
      await _pump(tester, onSource: picked.add);
      expect(find.text('iCloud Drive'), findsNothing);
      expect(find.text('Via the file picker'), findsOneWidget);
      await tester.tap(find.text('Google Drive'));
      expect(picked, [ImportSource.googleDrive]);
    });
  });

  testWidgets('Android without the Drive app: no Google Drive row', (
    tester,
  ) async {
    await _on(TargetPlatform.android, () async {
      GoogleDriveApp.installed.value = false;
      await _pump(tester);
      expect(find.text('Google Drive'), findsNothing);
      expect(find.text('Via the file picker'), findsNothing);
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

  testWidgets('shows connected accounts as sources, and opens Cloud accounts', (
    tester,
  ) async {
    const account = CloudAccount(
      service: CloudService.webDav,
      name: 'Band folder',
    );
    final opened = <CloudAccount>[];
    final windows = <String>[];
    await _pump(
      tester,
      accounts: [account],
      onAccount: opened.add,
      onConnectCloud: () => windows.add('connect'),
      onManageCloud: () => windows.add('manage'),
    );

    expect(find.text('Connect another service'), findsOneWidget);
    await tester.tap(find.text('Band folder'));
    expect(opened, [account]);

    await tester.tap(find.text('Manage'));
    await tester.tap(find.text('Connect another service'));
    expect(windows, ['manage', 'connect']);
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
    var connecting = 0;
    await _pump(
      tester,
      accounts: [account],
      offline: true,
      onAccount: opened.add,
      onConnectCloud: () => connecting++,
    );

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Manage'), findsNothing);
    await tester.tap(find.text('Band folder'));
    await tester.tap(find.text('Connect another service'));
    await tester.pump();
    expect(opened, isEmpty);
    expect(connecting, 0);
    // This device still works.
    expect(find.text('From Files'), findsOneWidget);
  });

  testWidgets('a server at home opens where Windows finds no internet', (
    tester,
  ) async {
    const account = CloudAccount(
      service: CloudService.webDav,
      name: 'Band folder',
    );
    const dropbox = CloudAccount(service: CloudService.dropbox, name: 'Mine');
    final opened = <CloudAccount>[];
    var connecting = 0;
    await _on(TargetPlatform.windows, () async {
      await _pump(
        tester,
        accounts: [account, dropbox],
        offline: true,
        onAccount: opened.add,
        onConnectCloud: () => connecting++,
      );
      await tester.tap(find.text('Band folder'));
      await tester.tap(find.text('Mine'));
      await tester.tap(find.text('Connect another service'));
    });
    expect(opened, [account]);
    expect(connecting, 1);
  });

  testWidgets('the shelf opens the Blank templates window', (tester) async {
    var opened = 0;
    await _pump(tester, onBlankPaper: () => opened++);
    await tester.tap(find.text('Templates'));
    expect(opened, 1);
  });

  testWidgets('the shelf sits beside the list on a wide screen', (
    tester,
  ) async {
    final apps = <OtherApp>[];
    await _pump(tester, onOtherApp: apps.add);

    expect(find.text('MORE'), findsOneWidget);
    expect(find.textContaining('Moving from another app?'), findsOneWidget);
    final shelf = tester.getTopLeft(find.text('MORE'));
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

    final shelf = tester.getTopLeft(find.text('MORE'));
    final list = tester.getTopLeft(find.text('THIS DEVICE'));
    expect(shelf.dy, greaterThan(list.dy));
    expect(find.textContaining('Moving from another app?'), findsNothing);
    expect(find.text('forScore'), findsOneWidget);
  });
}
