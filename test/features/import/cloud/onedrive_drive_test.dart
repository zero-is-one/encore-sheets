import 'dart:async';
import 'dart:convert';

import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/oauth/oauth.dart';
import 'package:encore_sheets/features/import/cloud/onedrive/onedrive_connect_view.dart';
import 'package:encore_sheets/features/import/cloud/onedrive/onedrive_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

class _Tokens implements OAuthTokenStore {
  int refreshes = 0;

  @override
  Future<String> accessToken({bool forceRefresh = false}) async {
    if (forceRefresh) refreshes++;
    return 'token';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _graph = 'https://graph.microsoft.com/v1.0/me/drive/root';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late List<http.Request> requests;
  late _Tokens tokens;

  OneDriveDrive drive(Future<http.Response> Function(http.Request) h) =>
      OneDriveDrive(
        tokens: tokens,
        client: MockClient((r) {
          requests.add(r);
          return h(r);
        }),
        sleep: (_) async {},
      );

  setUp(() {
    requests = [];
    tokens = _Tokens();
  });

  test('lists folders first, then importable files, over pages', () async {
    final d = drive((r) async {
      if (r.url.toString().startsWith('$_graph/children')) {
        return _json({
          'value': [
            {'name': 'notes.xlsx', 'file': <String, Object?>{}},
            {'name': 'zeta.pdf', 'size': 5, 'file': <String, Object?>{}},
            {'name': 'Music', 'folder': <String, Object?>{}},
            {
              'name': 'Shared',
              'remoteItem': {'folder': <String, Object?>{}},
            },
          ],
          '@odata.nextLink': 'https://graph.microsoft.com/v1.0/p2',
        });
      }
      return _json({
        'value': [
          {
            'name': 'Alpha.PDF',
            'size': 9,
            'lastModifiedDateTime': '2026-11-30T08:00:00Z',
            'file': <String, Object?>{},
          },
        ],
      });
    });

    final entries = await d.list(null);
    expect(entries.map((e) => e.name), ['Music', 'Alpha.PDF', 'zeta.pdf']);
    expect(entries.map((e) => e.id), ['/Music', '/Alpha.PDF', '/zeta.pdf']);
    expect(entries.first.folder, isTrue);
    expect(entries[1].size, 9);
    expect(entries[1].modified, DateTime.utc(2026, 11, 30, 8));
    expect(requests.first.headers['Authorization'], 'Bearer token');
  });

  test('lists a sub-folder by its path; ids stay paths', () async {
    final d = drive(
      (r) async => _json({
        'value': [
          {'name': 'Encore', 'folder': <String, Object?>{}},
        ],
      }),
    );
    final entries = await d.list(
      const CloudEntry(
        id: '/Music/Bach Suites',
        name: 'Bach Suites',
        folder: true,
      ),
    );
    expect(
      requests.single.url.path,
      '/v1.0/me/drive/root:/Music/Bach%20Suites:/children',
    );
    expect(entries.single.id, '/Music/Bach Suites/Encore');
  });

  test('downloads through the download link', () async {
    final d = drive((r) async {
      if (r.url.host == 'dl.example.com') {
        expect(r.headers.containsKey('Authorization'), isFalse);
        return http.Response.bytes([1, 2], 200);
      }
      expect(r.url.path, '/v1.0/me/drive/root:/Music/a.pdf');
      return _json({
        '@microsoft.graph.downloadUrl': 'https://dl.example.com/x',
      });
    });
    final bytes = await d.download(
      const CloudEntry(id: '/Music/a.pdf', name: 'a.pdf'),
    );
    expect(bytes, [1, 2]);
  });

  test('a refused sign-in is a bad login, after one renewal', () async {
    final d = drive((r) async => http.Response('', 401));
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
    expect(tokens.refreshes, 1);
    expect(
      requests.first.url.toString(),
      'https://graph.microsoft.com/v1.0/me',
    );
  });

  testWidgets('connect signs in, names the account and saves it', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final secrets = <String, String>{};
    SecretStore.fake = secrets;
    addTearDown(() => SecretStore.fake = null);
    final store = CloudAccounts.load();

    CloudAccount? result;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => result = await connectOneDrive(
                context,
                accounts: store,
                signIn: () async => OAuthTokens(
                  access: 'A',
                  refresh: 'R',
                  expires: DateTime.utc(2030),
                ),
                client: MockClient(
                  (r) async => _json({
                    'displayName': 'Anna',
                    'userPrincipalName': 'anna@example.com',
                  }),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(result?.service, CloudService.oneDrive);
    expect(result?.name, 'anna@example.com');
    final saved = jsonDecode(secrets.values.single) as Map;
    expect(saved['a'], 'A');
    expect(saved['r'], 'R');
  });

  testWidgets('signed in under another dialog, it closes itself, not that '
      'one', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SecretStore.fake = {};
    addTearDown(() => SecretStore.fake = null);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    final signedIn = Completer<OAuthTokens>();
    CloudAccount? result;
    unawaited(
      connectOneDrive(
        nav.currentContext!,
        accounts: CloudAccounts.load(),
        signIn: () => signedIn.future,
        client: MockClient((r) async => _json({'displayName': 'Anna'})),
      ).then((a) => result = a, onError: (Object _) => null),
    );
    await tester.pump(const Duration(seconds: 1));
    // A file sent to the app, while the browser was in front.
    unawaited(
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const Dialog(child: Text('settings')),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    signedIn.complete(
      OAuthTokens(access: 'A', refresh: 'R', expires: DateTime.utc(2030)),
    );
    await tester.pumpAndSettle();
    expect(result?.name, 'Anna');
    expect(find.text('settings'), findsOneWidget);
    expect(find.byType(OneDriveConnectView, skipOffstage: false), findsNothing);
  });
}
