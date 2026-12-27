import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/dropbox/dropbox_api.dart';
import 'package:encore_sheets/features/import/cloud/dropbox/dropbox_drive.dart';
import 'package:encore_sheets/features/import/cloud/oauth/oauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory tmp;
  late CloudAccounts accounts;
  late OAuthTokenStore tokens;
  late List<http.Request> calls;
  late http.Response Function(http.Request r) answer;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('dropbox_drive');
    await AppStorage.init(dir: tmp);
    SecretStore.fake = {};
    SecretStore.reset();
    calls = [];
    accounts = CloudAccounts.load();
    final account = await accounts.add(
      service: CloudService.dropbox,
      name: 'anna@example.com',
      secret: jsonEncode(
        OAuthTokens(
          access: 'tok',
          refresh: 'r1',
          expires: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ).toJson(),
      ),
    );
    tokens = OAuthTokenStore(accounts, account);
  });

  tearDown(() async {
    AppStorage.reset();
    SecretStore.fake = null;
    SecretStore.reset();
    await tmp.delete(recursive: true);
  });

  final client = MockClient((r) async {
    calls.add(r);
    return answer(r);
  });

  DropboxDrive drive() => DropboxDrive(
    tokens: tokens,
    api: DropboxApi.of(tokens, client: client, retryDelay: Duration.zero),
  );

  Map<String, Object?> argOf(http.Request r) =>
      (jsonDecode(r.headers['Dropbox-API-Arg'] ?? r.body) as Map).cast();

  test('lists folders first, then importable files, by name', () async {
    answer = (r) => r.url.path.endsWith('/continue')
        ? http.Response(
            jsonEncode({
              'entries': [
                {
                  '.tag': 'folder',
                  'name': 'archive',
                  'path_display': '/Music/archive',
                },
              ],
              'has_more': false,
            }),
            200,
          )
        : http.Response(
            jsonEncode({
              'entries': [
                {
                  '.tag': 'file',
                  'name': 'setup.exe',
                  'path_display': '/Music/setup.exe',
                },
                {
                  '.tag': 'file',
                  'name': 'Bach.pdf',
                  'path_display': '/Music/Bach.pdf',
                  'size': 42,
                },
                {
                  '.tag': 'folder',
                  'name': 'Choir',
                  'path_display': '/Music/Choir',
                },
              ],
              'cursor': 'c1',
              'has_more': true,
            }),
            200,
          );
    final entries = await drive().list(
      const CloudEntry(id: '/Music', name: 'Music', folder: true),
    );
    expect(argOf(calls.first)['path'], '/Music');
    expect(argOf(calls[1]), {'cursor': 'c1'});
    expect(calls.first.headers['Authorization'], 'Bearer tok');
    expect(entries.map((e) => e.name), ['archive', 'Choir', 'Bach.pdf']);
    expect(entries.last.id, '/Music/Bach.pdf');
    expect(entries.last.size, 42);
    expect(entries.first.folder, isTrue);
  });

  test('the top folder is listed with an empty path', () async {
    answer = (r) => http.Response('{"entries": [], "has_more": false}', 200);
    expect(await drive().list(null), isEmpty);
    expect(argOf(calls.single)['path'], '');
  });

  test('downloads a file by its path', () async {
    answer = (r) => http.Response.bytes([1, 2, 3], 200);
    final bytes = await drive().download(
      const CloudEntry(id: '/Música/Ave.pdf', name: 'Ave.pdf'),
    );
    expect(bytes, [1, 2, 3]);
    final r = calls.single;
    expect(r.url.host, 'content.dropboxapi.com');
    // Header-safe JSON: only ASCII, the rest escaped.
    final header = r.headers['Dropbox-API-Arg']!;
    expect(header.codeUnits.every((c) => c < 0x7f), isTrue);
    expect(header, contains('00fasica'));
    expect(argOf(r)['path'], '/Música/Ave.pdf');
  });

  test('an account disconnected during a refresh leaves no sign-in', () async {
    final account = tokens.account;
    final store = OAuthTokenStore(
      accounts,
      account,
      config: OAuthConfig(
        authorize: Uri.parse('https://auth.example/authorize'),
        token: Uri.parse('https://auth.example/token'),
        clientId: 'app',
        scopes: const [],
        mobileRedirect: Uri.parse('encore://oauth/dropbox'),
      ),
      client: MockClient((_) async {
        await accounts.remove(account);
        return http.Response('{"access_token": "new"}', 200);
      }),
    );
    expect(await store.accessToken(forceRefresh: true), 'new');
    expect(await accounts.secret(account), '');
  });

  test('a refused sign-in is a login error', () async {
    answer = (r) => http.Response('', 401);
    final store = OAuthTokenStore(
      accounts,
      tokens.account,
      config: OAuthConfig(
        authorize: Uri.parse('https://auth.example/authorize'),
        token: Uri.parse('https://auth.example/token'),
        clientId: 'app',
        scopes: const [],
        mobileRedirect: Uri.parse('encore://oauth/dropbox'),
      ),
      client: MockClient((r) async => http.Response('', 400)),
    );
    final d = DropboxDrive(
      tokens: store,
      api: DropboxApi.of(store, client: client, retryDelay: Duration.zero),
    );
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

  test('the account is named by its email', () async {
    answer = (r) => http.Response(
      jsonEncode({
        'email': 'anna@example.com',
        'name': {'display_name': 'Anna'},
      }),
      200,
    );
    final api = DropboxApi(
      token: ({bool forceRefresh = false}) async => 'tok',
      client: client,
    );
    expect(await DropboxDrive.accountName(api), 'anna@example.com');
    expect(calls.single.url.path, '/2/users/get_current_account');
  });

  test('a download or listing that stands still is given up', () async {
    final stalled = MockClient.streaming(
      (r, _) async => http.StreamedResponse(
        // Headers and a first piece, then nothing more.
        (StreamController<List<int>>()..add([1, 2, 3])).stream,
        200,
      ),
    );
    final d = DropboxDrive(
      tokens: tokens,
      api: DropboxApi(
        token: ({bool forceRefresh = false}) async => 'tok',
        client: stalled,
        quiet: const Duration(milliseconds: 50),
      ),
    );
    final unreachable = throwsA(
      isA<CloudError>().having(
        (e) => e.problem,
        'problem',
        CloudProblem.unreachable,
      ),
    );
    await expectLater(
      d.download(const CloudEntry(id: '/a.pdf', name: 'a.pdf')),
      unreachable,
    );
    await expectLater(d.list(null), unreachable);
  });
}
