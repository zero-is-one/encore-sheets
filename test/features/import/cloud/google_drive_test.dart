import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/google/google_drive.dart';
import 'package:encore_sheets/features/import/cloud/oauth/oauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _folderMime = 'application/vnd.google-apps.folder';

void main() {
  late Directory tmp;
  late CloudAccounts accounts;
  late List<http.Request> requests;
  var bad = {'old'};

  http.Response j(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  final client = MockClient((r) async {
    requests.add(r);
    if (r.url.host == 'oauth2.example.com') {
      return j({'access_token': 'new', 'expires_in': 3600});
    }
    if (bad.contains(r.headers['Authorization']?.substring(7))) {
      return j({}, 401);
    }
    final path = r.url.path;
    final q = r.url.queryParameters;
    if (path.endsWith('/about')) {
      return j({
        'user': {'emailAddress': 'anna@example.com', 'displayName': 'Anna'},
      });
    }
    if (path.endsWith('/files')) {
      final first = q['pageToken'] == null;
      return j({
        'files': first
            ? [
                {'id': 'p1', 'name': 'zeta.pdf', 'mimeType': 'application/pdf'},
                {'id': 'd1', 'name': 'Scores', 'mimeType': _folderMime},
                {'id': 'x1', 'name': 'notes.xlsx', 'mimeType': 'x'},
              ]
            : [
                {
                  'id': 'p2',
                  'name': 'Alpha.PDF',
                  'mimeType': 'application/pdf',
                  'size': '12',
                  'modifiedTime': '2026-12-01T10:00:00Z',
                },
                {'id': 'd2', 'name': 'archive', 'mimeType': _folderMime},
              ],
        if (first) 'nextPageToken': 'two',
      });
    }
    if (path.endsWith('/files/p2') && q['alt'] == 'media') {
      return http.Response.bytes([1, 2, 3], 200);
    }
    return j({}, 404);
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('google_drive');
    await AppStorage.init(dir: tmp);
    SecretStore.fake = {};
    accounts = CloudAccounts.load();
    requests = [];
    bad = {'old'};
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() async {
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  Future<GoogleDrive> drive() async {
    final account = await accounts.add(
      service: CloudService.googleDrive,
      name: 'anna@example.com',
      secret: jsonEncode(
        OAuthTokens(
          access: 'old',
          refresh: 'refresh',
          expires: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ).toJson(),
      ),
    );
    return GoogleDrive(
      tokens: OAuthTokenStore(
        accounts,
        account,
        config: OAuthConfig(
          authorize: Uri.parse('https://oauth2.example.com/auth'),
          token: Uri.parse('https://oauth2.example.com/token'),
          clientId: 'id',
          scopes: const [],
          mobileRedirect: Uri.parse('encore://x'),
        ),
        client: client,
      ),
      client: client,
    );
  }

  test('only a refused refresh means signed out', () async {
    Future<Object?> refreshed(int status) async {
      final d = await drive();
      final store = OAuthTokenStore(
        accounts,
        d.tokens.account,
        config: d.tokens.config,
        client: MockClient((_) async => http.Response('', status)),
      );
      try {
        await store.accessToken(forceRefresh: true);
        return null;
      } on Object catch (e) {
        return e;
      }
    }

    expect(await refreshed(503), isA<http.ClientException>());
    expect(await refreshed(429), isA<http.ClientException>());
    expect(await refreshed(400), isA<OAuthFailed>());
  });

  test(
    'lists the top: folders first, then importable files, by name',
    () async {
      final d = await drive();
      final list = await d.list(null);
      expect(list.map((e) => e.name), [
        'archive',
        'Scores',
        'Alpha.PDF',
        'zeta.pdf',
      ]);
      expect(list.first.folder, isTrue);
      expect(list[2].size, 12);
      final q = requests.firstWhere((r) => r.url.path.endsWith('/files'));
      expect(q.url.queryParameters['q'], "'root' in parents and trashed=false");
      // The first request got 401 and was sent again with a refreshed token.
      expect(
        requests.where((r) => r.url.host == 'oauth2.example.com'),
        hasLength(1),
      );
    },
  );

  test('lists a folder by id, downloads, checks', () async {
    final d = await drive();
    await d.list(const CloudEntry(id: 'd1', name: 'Scores', folder: true));
    expect(
      requests.last.url.queryParameters['q'],
      "'d1' in parents and trashed=false",
    );
    expect(await d.download(const CloudEntry(id: 'p2', name: 'Alpha.PDF')), [
      1,
      2,
      3,
    ]);
    await d.check();
    expect(requests.last.url.path, endsWith('/about'));
  });

  test('401 after a refresh is a bad login', () async {
    final d = await drive();
    bad = {'old', 'new'};
    await expectLater(
      d.check(),
      throwsA(
        isA<CloudError>().having(
          (e) => e.problem,
          'problem',
          CloudProblem.badLogin,
        ),
      ),
    );
  });

  testWidgets('connect signs in, reads the email and adds the account', (
    tester,
  ) async {
    CloudAccount? result;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => result = await connectGoogleDrive(
                context,
                accounts: accounts,
                client: client,
                signIn: () async => OAuthTokens(
                  access: 'fresh',
                  refresh: 'r',
                  expires: DateTime.utc(2100),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('open'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(result?.name, 'anna@example.com');
    expect(result?.service, CloudService.googleDrive);
    expect(accounts.all.single.name, 'anna@example.com');
    final secret =
        jsonDecode(await accounts.secret(accounts.all.single)) as Map;
    expect(secret['a'], 'fresh');

    // The same account again.
    final first = result!;
    accounts.setSignedOut(first.id, true);
    result = null;
    await tester.runAsync(() async {
      await tester.tap(find.text('open'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect((result?.id, result?.signedOut), (first.id, false));
    expect(accounts.all, hasLength(1));
  });

  testWidgets('connect: a failed sign-in offers Try again; Cancel is null', (
    tester,
  ) async {
    CloudAccount? result = const CloudAccount(
      service: CloudService.webDav,
      name: 'x',
    );
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => result = await connectGoogleDrive(
                context,
                accounts: accounts,
                client: client,
                signIn: () async => throw const OAuthFailed('timeout'),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(accounts.all, isEmpty);
  });
}
