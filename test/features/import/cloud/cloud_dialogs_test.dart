import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/cloud_thumbnails.dart';
import 'package:encore_sheets/features/import/cloud/widgets/cloud_browser_dialog.dart';
import 'package:encore_sheets/features/import/cloud/widgets/webdav_connect_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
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

/// A drive with one picture, which changes when [version] goes up.
class _ChangingDrive implements CloudDrive {
  int version = 1;

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) async => [
    CloudEntry(
      id: 'page.png',
      name: 'Page.png',
      size: 10,
      modified: DateTime.utc(2026, 12, version),
    ),
  ];

  @override
  Future<Uint8List> download(CloudEntry file) async =>
      Uint8List.fromList('version $version'.codeUnits);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [_ChangingDrive], whose downloads fail while [offline].
class _OfflineDrive extends _ChangingDrive {
  bool offline = true;
  int asked = 0;

  @override
  Future<Uint8List> download(CloudEntry file) async {
    asked++;
    if (offline) throw const CloudError(CloudProblem.status, status: 500);
    return img.encodePng(img.Image(width: 3, height: 4));
  }
}

/// A drive with three PDFs, whose downloads wait for [answers].
class _SlowDrive implements CloudDrive {
  final asked = <String>[];
  final answers = <Completer<Uint8List>>[];

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) async => [
    for (final n in ['A', 'B', 'C']) CloudEntry(id: n, name: '$n.pdf', size: 9),
  ];

  @override
  Future<Uint8List> download(CloudEntry file) {
    asked.add(file.id);
    answers.add(Completer());
    return answers.last.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

  testWidgets('a login typed into the address is kept as any other', (
    tester,
  ) async {
    final store = CloudAccounts.load();
    final result = await _launch(
      tester,
      (context) => connectWebDav(
        context,
        accounts: store,
        client: MockClient(
          (r) async => http.Response(
            '<d:multistatus xmlns:d="DAV:"/>',
            r.headers['Authorization'] ==
                    'Basic ${base64.encode(utf8.encode('anna:s3cret'))}'
                ? 207
                : 401,
          ),
        ),
      ),
    );
    await tester.enterText(
      find.byType(TextField).first,
      'https://anna:s3cret@nas.example/dav',
    );
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    final account = result()!;
    expect(account.server, 'https://nas.example/dav/');
    expect(account.user, 'anna');
    expect(await store.secret(account), 's3cret');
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

  test('a file changed in the cloud is downloaded again', () async {
    CloudThumbnails.enabled = true;
    addTearDown(() => CloudThumbnails.enabled = false);
    final drive = _ChangingDrive();
    final thumbs = CloudThumbnails(Future.value(drive));
    Future<String> read(Future<Uint8List?> bytes) async =>
        String.fromCharCodes((await bytes)!);
    final had = (await drive.list(null)).single;
    expect(await read(thumbs.of(had)), 'version 1');

    drive.version = 2;
    final now = (await drive.list(null)).single;
    expect(thumbs.ready(now), isNull);
    expect(await read(thumbs.download(now)), 'version 2');
    expect(await read(thumbs.of(now)), 'version 2');
  });

  testWidgets('Refresh tries the pictures that failed again', (tester) async {
    // Wide enough for the grid.
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    CloudThumbnails.enabled = true;
    addTearDown(() => CloudThumbnails.enabled = false);
    const account = CloudAccount(service: CloudService.webDav, name: 'anna');
    final drive = _OfflineDrive();
    await _launch<List<XFile>>(
      tester,
      (context) => browseCloud(context, account, drive: drive),
    );
    expect(drive.asked, 1);
    expect(find.byType(Image), findsNothing);
    drive.offline = false;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(drive.asked, 2);
    expect(find.byType(Image), findsOneWidget);
    // One that's drawn isn't downloaded again.
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(drive.asked, 2);
  });

  testWidgets('Refresh takes a ticked file as it is now', (tester) async {
    const account = CloudAccount(service: CloudService.webDav, name: 'anna');
    final drive = _ChangingDrive();
    final result = await _launch<List<XFile>>(
      tester,
      (context) => browseCloud(context, account, drive: drive),
    );
    await tester.tap(find.text('Page.png'));
    drive.version = 2;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    final file = result()!.single;
    expect(await file.readAsString(), 'version 2');
    expect(fileSources[file]?.modified, DateTime.utc(2026, 12, 2));
  });

  testWidgets('closing it stops the downloads still to come', (tester) async {
    const account = CloudAccount(service: CloudService.webDav, name: 'anna');
    for (final close in [
      () => tester.tap(find.text('Cancel')),
      () => tester.tapAt(const Offset(2, 2)),
    ]) {
      final drive = _SlowDrive();
      final result = await _launch<List<XFile>>(
        tester,
        (context) => browseCloud(context, account, drive: drive),
      );
      await tester.tap(find.text('Select all'));
      await tester.pump();
      await tester.tap(find.text('Import 3 files'));
      await tester.pump();
      expect(drive.asked, ['A']);
      await close();
      // While it's still fading away.
      await tester.pump();
      drive.answers.single.complete(Uint8List(1));
      await tester.pumpAndSettle();
      expect(drive.asked, ['A']);
      expect(result(), isNull);
      expect(find.text('open'), findsOneWidget);
    }
  });

  testWidgets('asks before downloading; a no stays in the browser', (
    tester,
  ) async {
    const account = CloudAccount(service: CloudService.webDav, name: 'anna');
    final drive = _SlowDrive();
    final asked = <List<String>>[];
    var go = false;
    await _launch<List<XFile>>(
      tester,
      (context) => browseCloud(
        context,
        account,
        drive: drive,
        before: (named) async {
          asked.add([for (final f in named) f.name]);
          return go;
        },
      ),
    );
    await tester.tap(find.text('Select all'));
    await tester.pump();
    await tester.tap(find.text('Import 3 files'));
    await tester.pumpAndSettle();
    expect(asked.single, ['A.pdf', 'B.pdf', 'C.pdf']);
    expect(drive.asked, isEmpty);
    go = true;
    await tester.tap(find.text('Import 3 files'));
    await tester.pump();
    expect(drive.asked, ['A']);
  });

  testWidgets('a file that fails is named, the others are kept', (
    tester,
  ) async {
    const account = CloudAccount(service: CloudService.webDav, name: 'anna');
    final drive = _SlowDrive();
    final result = await _launch<List<XFile>>(
      tester,
      (context) => browseCloud(context, account, drive: drive),
    );
    await tester.tap(find.text('Select all'));
    await tester.pump();
    await tester.tap(find.text('Import 3 files'));
    await tester.pump();
    drive.answers[0].complete(Uint8List(1));
    await tester.pump();
    drive.answers[1].completeError(
      const CloudError(CloudProblem.status, status: 500),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Couldn’t download B.pdf.'), findsOneWidget);
    expect(drive.asked, ['A', 'B']);

    // Again: only what's missing, also when listed anew.
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import 3 files'));
    await tester.pump();
    expect(find.textContaining('Couldn’t download'), findsNothing);
    drive.answers[2].complete(Uint8List(2));
    await tester.pump();
    drive.answers[3].complete(Uint8List(3));
    await tester.pumpAndSettle();
    expect(drive.asked, ['A', 'B', 'B', 'C']);
    final files = result()!;
    expect([for (final f in files) f.name], ['A.pdf', 'B.pdf', 'C.pdf']);
    expect([for (final f in files) await f.length()], [1, 2, 3]);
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
