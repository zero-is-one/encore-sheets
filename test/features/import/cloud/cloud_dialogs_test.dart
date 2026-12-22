import 'dart:async';
import 'dart:typed_data';

import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/widgets/cloud_browser_dialog.dart';
import 'package:encore_sheets/features/import/cloud/widgets/webdav_connect_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _root = CloudEntry(id: 'root/', name: 'Scores', folder: true);

/// A drive with one folder holding one PDF, and a PDF at the top.
class _FakeDrive implements CloudDrive {
  @override
  Future<void> check() async {}

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) async => folder == null
      ? const [_root, CloudEntry(id: 'top.pdf', name: 'Top.pdf', size: 10)]
      : const [CloudEntry(id: 'root/in.pdf', name: 'Inside.pdf')];

  @override
  Future<CloudEntry?> latest(CloudEntry file) async => file;

  @override
  Future<Uint8List> download(CloudEntry file) async =>
      Uint8List.fromList(file.name.codeUnits);
}

/// Opens [open] from a button and returns what it completed with.
Future<T? Function()> _launch<T>(
  WidgetTester tester,
  Future<T?> Function(BuildContext) open,
) async {
  T? result;
  await tester.pumpWidget(
    LocalizedApp(
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async => result = await open(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return () => result;
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SecretStore.fake = {};
  });
  tearDown(() => SecretStore.fake = null);

  testWidgets('cancelling a WebDAV connection keeps no account', (
    tester,
  ) async {
    final store = CloudAccounts.load();
    final answer = Completer<http.Response>();
    await _launch(
      tester,
      (context) => connectWebDav(
        context,
        accounts: store,
        client: MockClient((_) => answer.future),
      ),
    );
    await tester.enterText(
      find.byType(TextField).first,
      'cloud.example.com/dav',
    );
    await tester.tap(find.text('Connect'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    answer.complete(http.Response('<d:multistatus xmlns:d="DAV:"/>', 207));
    await tester.pumpAndSettle();
    expect(store.all, isEmpty);
  });

  testWidgets('connects a WebDAV server once it answers', (tester) async {
    final store = CloudAccounts.load();
    var status = 401;
    final result = await _launch(
      tester,
      (context) => connectWebDav(
        context,
        accounts: store,
        client: MockClient(
          (_) async => http.Response('<d:multistatus xmlns:d="DAV:"/>', status),
        ),
      ),
    );

    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the server’s address.'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'cloud.example.com/dav');
    await tester.enterText(fields.at(1), 'anna');
    await tester.enterText(fields.at(2), 'pw');
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(
      find.text('The server didn’t accept that user name and password.'),
      findsOneWidget,
    );
    expect(store.all, isEmpty);

    status = 207;
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    final account = result()!;
    expect(account.service, CloudService.webDav);
    expect(account.name, 'anna@cloud.example.com');
    expect(account.server, 'https://cloud.example.com/dav/');
    expect(await store.secret(account), 'pw');
  });

  testWidgets('browses folders and downloads the ticked files', (tester) async {
    const account = CloudAccount(
      service: CloudService.webDav,
      name: 'anna@cloud.example.com',
    );
    final result = await _launch<List<XFile>>(
      tester,
      (context) => browseCloud(context, account, drive: _FakeDrive()),
    );

    expect(find.text('Import'), findsOneWidget);
    await tester.tap(find.text('Top.pdf'));
    await tester.pump();
    expect(find.text('Import 1 file'), findsOneWidget);

    await tester.tap(find.text('Scores'));
    await tester.pumpAndSettle();
    expect(find.text('Top.pdf'), findsNothing);
    await tester.tap(find.text('Inside.pdf'));
    await tester.pump();
    expect(find.text('Import 2 files'), findsOneWidget);

    await tester.tap(find.text('Import 2 files'));
    await tester.pumpAndSettle();
    final files = result()!;
    expect(files.map((f) => f.name), ['Top.pdf', 'Inside.pdf']);
    expect(await files.last.readAsString(), 'Inside.pdf');
  });

  testWidgets('a big window shows thumbnails, select all and search', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const account = CloudAccount(
      service: CloudService.webDav,
      name: 'anna@cloud.example.com',
    );
    final result = await _launch<List<XFile>>(
      tester,
      (context) => browseCloud(context, account, drive: _FakeDrive()),
    );

    // Tiles name files without their extension; the toggle is there.
    expect(find.text('Top'), findsOneWidget);
    expect(find.byTooltip('List'), findsOneWidget);

    await tester.tap(find.text('Select all'));
    await tester.pump();
    expect(find.text('Import 1 file'), findsOneWidget);
    expect(find.text('Select none'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('Nothing here matches “zzz”.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sco');
    await tester.pump();
    expect(find.text('Top'), findsNothing);

    // Into the folder and back up by its path.
    await tester.tap(find.text('Scores'));
    await tester.pumpAndSettle();
    expect(find.text('Inside'), findsOneWidget);
    await tester.tap(find.text('WebDAV server').last);
    await tester.pumpAndSettle();
    expect(find.text('Top'), findsOneWidget);

    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(result()!.map((f) => f.name), ['Top.pdf']);
  });
}
