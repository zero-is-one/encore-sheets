import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/google/google_picker.dart';
import 'package:encore_sheets/features/import/cloud/nextcloud/nextcloud_connect_dialog.dart';
import 'package:encore_sheets/features/import/cloud/nextcloud/nextcloud_login.dart';
import 'package:encore_sheets/features/import/cloud/oauth/oauth.dart';
import 'package:encore_sheets/features/import/cloud/widgets/cloud_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// Opens [child] in a cloud dialog from a button; returns what it closed
/// with.
Future<T? Function()> _launch<T>(WidgetTester tester, Widget child) async {
  T? result;
  await tester.pumpWidget(
    LocalizedApp(
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async =>
                result = await showCloudDialog<T>(context, child: child),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return () => result;
}

/// Google's answer about whose Drive it is.
http.Response _anna() => http.Response(
  jsonEncode({
    'user': {'emailAddress': 'anna@example.com'},
  }),
  200,
);

/// Lets fake network answers arrive (spinners never settle).
Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// A Nextcloud that grants access after [pendingPolls] polls, and answers
/// WebDAV for user "anna" (once [filesAnswer] is done).
MockClient _nextcloud({int pendingPolls = 0, Future<void>? filesAnswer}) {
  var polls = 0;
  return MockClient((r) async {
    final path = r.url.path;
    if (path == '/index.php/login/v2') {
      return http.Response(
        jsonEncode({
          'poll': {
            'token': 't',
            'endpoint': 'https://cloud.example.com/login/v2/poll',
          },
          'login': 'https://cloud.example.com/login/v2/flow/x',
        }),
        200,
      );
    }
    if (path == '/login/v2/poll') {
      if (polls++ < pendingPolls) return http.Response('', 404);
      return http.Response(
        jsonEncode({
          'server': 'https://cloud.example.com',
          'loginName': 'anna',
          'appPassword': 'app-pw',
        }),
        200,
      );
    }
    if (path == '/ocs/v1.php/cloud/user') {
      return http.Response(
        jsonEncode({
          'ocs': {
            'data': {'id': 'anna', 'display-name': 'Anna'},
          },
        }),
        200,
      );
    }
    if (r.method == 'PROPFIND' && path == '/remote.php/dav/files/anna/') {
      await filesAnswer;
      return http.Response('<d:multistatus xmlns:d="DAV:"/>', 207);
    }
    return http.Response('', 404);
  });
}

/// A drive whose requests answer with [problem] (null: fine).
class _Drive implements CloudDrive {
  CloudProblem? problem;

  Future<T> _answer<T>(T value) async {
    if (problem case final p?) throw CloudError(p);
    return value;
  }

  @override
  Future<void> check() => _answer(null);

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) => _answer(const []);

  @override
  Future<CloudEntry?> latest(CloudEntry file) => _answer(file);

  @override
  Future<Uint8List> download(CloudEntry file) => _answer(Uint8List(0));
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SecretStore.fake = {};
  });
  tearDown(() => SecretStore.fake = null);

  testWidgets('connects Nextcloud through its sign-in page', (tester) async {
    final store = CloudAccounts.load();
    final opened = <Uri>[];
    final client = _nextcloud();
    final result = await _launch<CloudAccount>(
      tester,
      NextcloudConnectView(
        accounts: store,
        client: client,
        signIn: () => NextcloudSignIn(client: client, interval: Duration.zero),
        openPage: (u) async {
          opened.add(u);
          return true;
        },
      ),
    );

    expect(find.text('Connect Nextcloud'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cloud.example.com');
    await tester.tap(find.text('Connect'));
    await _run(tester);

    expect(opened, [Uri.parse('https://cloud.example.com/login/v2/flow/x')]);
    final account = result()!;
    expect(account.service, CloudService.nextcloud);
    expect(account.name, 'Anna (cloud.example.com)');
    expect(
      account.server,
      'https://cloud.example.com/remote.php/dav/files/anna/',
    );
    expect(account.user, 'anna');
    expect(await store.secret(account), 'app-pw');
  });

  testWidgets('cancelling the Nextcloud sign-in goes back to the address', (
    tester,
  ) async {
    final store = CloudAccounts.load();
    final client = _nextcloud(pendingPolls: 1 << 30);
    await _launch<CloudAccount>(
      tester,
      NextcloudConnectView(
        accounts: store,
        client: client,
        signIn: () => NextcloudSignIn(
          client: client,
          interval: const Duration(milliseconds: 20),
        ),
        openPage: (_) async => true,
      ),
    );
    await tester.enterText(find.byType(TextField), 'cloud.example.com');
    await tester.tap(find.text('Connect'));
    await _run(tester);
    expect(
      find.text('Finish signing in in your browser, then come back.'),
      findsOneWidget,
    );
    expect(find.text('Open the page again'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await _run(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(store.all, isEmpty);
  });

  testWidgets('cancelling while Nextcloud’s files are checked keeps nothing', (
    tester,
  ) async {
    final store = CloudAccounts.load();
    final files = Completer<void>();
    final client = _nextcloud(filesAnswer: files.future);
    await _launch<CloudAccount>(
      tester,
      NextcloudConnectView(
        accounts: store,
        client: client,
        signIn: () => NextcloudSignIn(client: client, interval: Duration.zero),
        openPage: (_) async => true,
      ),
    );
    await tester.enterText(find.byType(TextField), 'cloud.example.com');
    await tester.tap(find.text('Connect'));
    await _run(tester);
    await tester.tap(find.text('Cancel'));
    files.complete();
    await _run(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(store.all, isEmpty);
  });

  testWidgets('Google’s picker: downloads the importable picked files', (
    tester,
  ) async {
    final asked = <String>[];
    // Connected before, and signed out since: picking signs it in again.
    final store = CloudAccounts.load();
    final old = await store.add(
      service: CloudService.googleDrive,
      name: 'anna@example.com',
    );
    store.setSignedOut(old.id, true);
    final result = await _launch<List<XFile>>(
      tester,
      GooglePickView(
        accounts: store,
        authorize: () async => (
          tokens: OAuthTokens(
            access: 'acc',
            refresh: '',
            expires: DateTime.utc(2100),
          ),
          answer: {'picked_file_ids': 'f1,f2', 'code': 'c'},
        ),
        client: MockClient((r) async {
          asked.add(r.url.toString());
          if (r.headers['Authorization'] != 'Bearer acc') {
            return http.Response('', 401);
          }
          final id = r.url.pathSegments.last;
          if (id == 'about') return _anna();
          if (r.url.queryParameters['fields'] case final f?
              when f.startsWith('name')) {
            final name = id == 'f1' ? 'Sonata.pdf' : 'notes.xlsx';
            return http.Response(jsonEncode({'name': name}), 200);
          }
          return http.Response('%PDF', 200);
        }),
      ),
    );
    await _run(tester);

    final files = result()!;
    expect(files.map((f) => f.name), ['Sonata.pdf']);
    // Where to look for a newer copy later.
    final source = fileSources[files.single]!;
    expect((source.account, source.file), (old.id, 'f1'));
    expect(await files.single.readAsString(), '%PDF');
    // The .xlsx was looked at, never downloaded.
    expect(asked.where((u) => u.contains('alt=media')), hasLength(1));
    expect(find.text('That file couldn’t be read'), findsOneWidget);
    expect(store.all.single.id, old.id);
    expect(store.all.single.signedOut, isFalse);
    expect(await store.secret(store.all.single), contains('acc'));
    await tester.pump(const Duration(seconds: 8));
  });

  /// Picks files named and typed as [drive] says (by id).
  Future<List<XFile>? Function()> pick(
    WidgetTester tester,
    Map<String, (String, String)> drive,
  ) async {
    final result = await _launch<List<XFile>>(
      tester,
      GooglePickView(
        accounts: CloudAccounts.load(),
        authorize: () async => (
          tokens: OAuthTokens(
            access: 'acc',
            refresh: '',
            expires: DateTime.utc(2100),
          ),
          answer: {'picked_file_ids': drive.keys.join(',')},
        ),
        client: MockClient((r) async {
          final id = r.url.pathSegments.last;
          if (id == 'about') return _anna();
          final fields = r.url.queryParameters['fields']?.split(',');
          if (fields == null) return http.Response('%PDF', 200);
          final (name, type) = drive[id]!;
          return http.Response(
            jsonEncode({
              'name': name,
              if (fields.contains('mimeType')) 'mimeType': type,
            }),
            200,
          );
        }),
      ),
    );
    await _run(tester);
    return result;
  }

  testWidgets('Google’s picker: the type gives a missing extension', (
    tester,
  ) async {
    final result = await pick(tester, {
      'f1': ('Sonata Op.27', 'application/pdf'),
      'f2': ('Scan', 'image/jpeg'),
      'f3': ('Waltz.PDF', 'application/pdf'),
    });
    final files = result()!;
    expect(files.map((f) => f.name), [
      'Sonata Op.27.pdf',
      'Scan.jpg',
      'Waltz.PDF',
    ]);
    expect(fileSources[files.first]!.file, 'f1');
  });

  testWidgets('Google’s picker: says how many files it can’t import', (
    tester,
  ) async {
    const type = 'application/vnd.google-apps.document';
    final result = await pick(tester, {'f1': ('A', type), 'f2': ('B', type)});
    expect(result(), isNull);
    expect(find.text('2 files couldn’t be read'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('Google’s picker: a file that fails leaves the others', (
    tester,
  ) async {
    final asked = <Uri>[];
    final result = await _launch<List<XFile>>(
      tester,
      GooglePickView(
        accounts: CloudAccounts.load(),
        authorize: () async => (
          tokens: OAuthTokens(
            access: 'acc',
            refresh: '',
            expires: DateTime.utc(2100),
          ),
          answer: {'picked_file_ids': 'f1,f2,f3', 'code': 'c'},
        ),
        client: MockClient((r) async {
          final id = r.url.pathSegments.last;
          if (id == 'about') return _anna();
          asked.add(r.url);
          if (id == 'f2') return http.Response('', 404);
          if (r.url.queryParameters.containsKey('fields')) {
            return http.Response(jsonEncode({'name': '$id.pdf'}), 200);
          }
          return http.Response('%PDF', 200);
        }),
      ),
    );
    await _run(tester);
    expect(result()!.map((f) => f.name), ['f1.pdf', 'f3.pdf']);
    // Shared drives too.
    expect(
      asked.map((u) => u.queryParameters['supportsAllDrives']),
      everyElement('true'),
    );
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('Google’s picker: asks before downloading', (tester) async {
    final downloaded = <String>[];
    List<String>? asked;
    final result = await _launch<List<XFile>>(
      tester,
      GooglePickView(
        accounts: CloudAccounts.load(),
        before: (named) async {
          asked = [for (final f in named) f.name];
          return false;
        },
        authorize: () async => (
          tokens: OAuthTokens(
            access: 'acc',
            refresh: '',
            expires: DateTime.utc(2100),
          ),
          answer: {
            'picked_file_ids': [for (var i = 0; i < 9; i++) 'f$i'].join(','),
          },
        ),
        client: MockClient((r) async {
          final id = r.url.pathSegments.last;
          if (id == 'about') return _anna();
          if (!r.url.queryParameters.containsKey('fields')) downloaded.add(id);
          return http.Response(jsonEncode({'name': '$id.pdf'}), 200);
        }),
      ),
    );
    await _run(tester);
    expect(asked, [for (var i = 0; i < 9; i++) 'f$i.pdf']);
    expect(downloaded, isEmpty);
    expect(result(), isNull);
    expect(find.byType(GooglePickView), findsNothing);
  });

  testWidgets('Google’s picker: a failed sign-in says so', (tester) async {
    final store = CloudAccounts.load();
    await _launch<List<XFile>>(
      tester,
      GooglePickView(
        accounts: store,
        authorize: () async => throw const OAuthFailed('timeout'),
      ),
    );
    await _run(tester);
    expect(
      find.text('Couldn’t sign in to Google Drive. Try again, or cancel.'),
      findsOneWidget,
    );
    expect(store.all, isEmpty);
  });

  test('Google’s picker suggests the tapped account', () {
    const account = CloudAccount(
      service: CloudService.googleDrive,
      name: 'anna@example.com',
    );
    expect(
      googlePickerConfig(account: account).extra['login_hint'],
      'anna@example.com',
    );
    expect(googlePickerConfig().extra, isNot(contains('login_hint')));
  });

  testWidgets('Google’s picker: nothing picked connects, offers Try again', (
    tester,
  ) async {
    final store = CloudAccounts.load();
    await _launch<List<XFile>>(
      tester,
      GooglePickView(
        accounts: store,
        client: MockClient((_) async => _anna()),
        authorize: () async => (
          tokens: OAuthTokens(
            access: 'a',
            refresh: '',
            expires: DateTime.utc(2100),
          ),
          answer: const <String, String>{},
        ),
      ),
    );
    await _run(tester);
    expect(find.text('No files came back from Google Drive.'), findsOneWidget);
    expect(store.all.single.name, 'anna@example.com');
    expect(find.text('Try again'), findsOneWidget);
  });

  test('a refused login marks the account signed out until it works', () async {
    final store = CloudAccounts.load();
    final account = await store.add(
      service: CloudService.webDav,
      name: 'Band folder',
      secret: 'pw',
    );
    final inner = _Drive()..problem = CloudProblem.badLogin;
    final drive = CloudDrive.watched(inner, store, account.id);

    await expectLater(drive.list(null), throwsA(isA<CloudError>()));
    expect(store.byId(account.id)!.signedOut, isTrue);

    // Other failures say nothing about the login.
    inner.problem = CloudProblem.unreachable;
    await expectLater(drive.check(), throwsA(isA<CloudError>()));
    expect(store.byId(account.id)!.signedOut, isTrue);

    inner.problem = null;
    await drive.list(null);
    expect(store.byId(account.id)!.signedOut, isFalse);
  });
}
