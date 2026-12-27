import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/widgets/cloud_accounts_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _home = CloudAccount(
  id: 'a',
  service: CloudService.nextcloud,
  name: 'anna@cloud.example.com',
);
const _choir = CloudAccount(
  id: 'b',
  service: CloudService.nextcloud,
  name: 'choir@cloud.example.com',
);

/// What the window asked for, in order.
final _asked = <Object>[];

Future<void> _pump(
  WidgetTester tester, {
  List<CloudAccount> accounts = const [],
  bool offline = false,
  CloudService? initial,
  double width = 600,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          height: 380,
          child: CloudAccountsPanel(
            key: UniqueKey(),
            accounts: accounts,
            offline: offline,
            initial: initial,
            onClose: () => _asked.add('close'),
            onOpen: (a) => _asked.add(('open', a.id)),
            onReconnect: (a) => _asked.add(('sign in', a.id)),
            onConnect: _asked.add,
            onPickFiles: () => _asked.add('picker'),
            onDisconnect: (a) => _asked.add(('disconnect', a.id)),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    _asked.clear();
  });

  testWidgets('connects only the services this build can', (tester) async {
    // Tests are built without client ids: no Google, Dropbox or OneDrive.
    await _pump(tester);
    for (final name in ['Google Drive', 'Dropbox', 'OneDrive']) {
      expect(find.text(name), findsNothing);
    }
    expect(find.text('Your server’s address, then sign in'), findsOneWidget);
    await tester.tap(find.text('Connect Nextcloud'));

    await tester.tap(find.text('WebDAV server'));
    await tester.pump();
    expect(find.text('Address, user name and password'), findsOneWidget);
    await tester.tap(find.text('Connect a WebDAV server'));
    expect(_asked, [CloudService.nextcloud, CloudService.webDav]);
  });

  testWidgets('lists a service’s accounts, then a row that adds one', (
    tester,
  ) async {
    await _pump(tester, accounts: [_home, _choir]);
    await tester.tap(find.text('Open files').last);
    await tester.tap(find.byTooltip('Disconnect').first);
    final add = find.text('Add another account');
    expect(
      tester.getTopLeft(add).dy,
      greaterThan(tester.getBottomLeft(find.text(_choir.name)).dy),
    );
    await tester.tap(add);
    expect(_asked, [
      ('open', 'b'),
      ('disconnect', 'a'),
      CloudService.nextcloud,
    ]);
  });

  testWidgets('opens on the service asked for', (tester) async {
    await _pump(tester, accounts: [_home], initial: CloudService.webDav);
    expect(find.text('Connect a WebDAV server'), findsOneWidget);
    expect(find.text(_home.name), findsNothing);
  });

  testWidgets('a signed-out account signs in again', (tester) async {
    await _pump(tester, accounts: [_home.copyWith(signedOut: true)]);
    expect(find.text('Signed out'), findsOneWidget);
    expect(find.text('Open files'), findsNothing);
    await tester.tap(find.text('Sign in'));
    expect(_asked, [('sign in', 'a')]);
  });

  testWidgets('offline: accounts can only be disconnected', (tester) async {
    await _pump(tester, accounts: [_home], offline: true);
    expect(find.text('Offline'), findsOneWidget);
    await tester.tap(find.text('Open files'));
    await tester.tap(find.text('Add another account'));
    expect(_asked, isEmpty);
    await tester.tap(find.byTooltip('Disconnect'));
    expect(_asked, [('disconnect', 'a')]);
  });

  testWidgets('offline on Windows, a server at home still opens', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await _pump(tester, accounts: [_home], offline: true);
      await tester.tap(find.text('Open files'));
      await tester.tap(find.text('Add another account'));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
    expect(_asked, [('open', 'a'), CloudService.nextcloud]);
  });

  testWidgets('Google Drive picks files; its last account can go even when '
      'this build can’t connect it', (tester) async {
    const google = CloudAccount(
      id: 'g',
      service: CloudService.googleDrive,
      name: 'anna@gmail.com',
    );
    await _pump(tester, accounts: [google]);
    await tester.tap(find.text('Pick files'));
    await tester.tap(find.text('Add another account'));
    await tester.tap(find.byTooltip('Disconnect'));
    expect(_asked, [('open', 'g'), ('disconnect', 'g')]);
  });

  testWidgets('iCloud Drive opens the file picker, offline too', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await _pump(tester, offline: true, initial: CloudService.iCloudDrive);
      await tester.tap(find.text('Open the file picker'));
      expect(_asked, ['picker']);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('narrow: services are icons, and everything still fits', (
    tester,
  ) async {
    await _pump(tester, accounts: [_home, _choir], width: 312);
    expect(find.text('Cloud accounts'), findsNothing);
    expect(find.text('Open files'), findsNWidgets(2));
    await tester.tap(find.byTooltip('WebDAV server'));
    await tester.pump();
    expect(find.text('Connect a WebDAV server'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    expect(_asked, ['close']);
  });
}
