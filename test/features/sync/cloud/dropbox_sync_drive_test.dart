import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/dropbox/dropbox_api.dart';
import 'package:encore_sheets/features/import/cloud/oauth/oauth.dart';
import 'package:encore_sheets/features/sync/cloud/dropbox_sync_drive.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A recorded request: its endpoint, its arguments and its body.
typedef Call = ({String endpoint, Map<String, Object?> arg, List<int> body});

void main() {
  late Directory tmp;
  late OAuthTokenStore tokens;
  late List<Call> calls;
  late http.Response Function(Call c) answer;

  final tokenUri = Uri.parse('https://auth.example/token');

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('dropbox_sync');
    await AppStorage.init(dir: tmp);
    SecretStore.fake = {};
    SecretStore.reset();
    calls = [];
    final accounts = CloudAccounts.load();
    final account = await accounts.add(
      service: CloudService.dropbox,
      name: 'anna@example.com',
      secret: jsonEncode(
        OAuthTokens(
          access: 'old',
          refresh: 'r1',
          expires: DateTime.now().toUtc().add(const Duration(hours: 1)),
          clientId: 'app',
        ).toJson(),
      ),
    );
    tokens = OAuthTokenStore(
      accounts,
      account,
      config: OAuthConfig(
        authorize: Uri.parse('https://auth.example/authorize'),
        token: tokenUri,
        clientId: 'app',
        scopes: const [],
        mobileRedirect: Uri.parse('encore://oauth/dropbox'),
      ),
      client: MockClient((r) async {
        calls.add((endpoint: 'token', arg: const {}, body: const []));
        return http.Response(
          jsonEncode({'access_token': 'new', 'expires_in': 14400}),
          200,
        );
      }),
    );
  });

  tearDown(() async {
    AppStorage.reset();
    SecretStore.fake = null;
    SecretStore.reset();
    await tmp.delete(recursive: true);
  });

  DropboxSyncDrive drive({int singleUploadLimit = 150 << 20, int chunk = 4}) {
    final client = MockClient((r) async {
      final endpoint = r.url.path.replaceFirst('/2/', '');
      final header = r.headers['Dropbox-API-Arg'];
      final arg = header != null
          ? jsonDecode(header)
          : (r.body.isEmpty ? null : jsonDecode(r.body));
      final c = (
        endpoint: endpoint,
        arg: arg is Map ? arg.cast<String, Object?>() : <String, Object?>{},
        body: header != null ? r.bodyBytes : const <int>[],
      );
      calls.add(c);
      expect(r.headers['Authorization'], startsWith('Bearer '));
      return answer(c);
    });
    return DropboxSyncDrive(
      tokens: tokens,
      folder: 'Encore Sync/',
      api: DropboxApi.of(tokens, client: client, retryDelay: Duration.zero),
      singleUploadLimit: singleUploadLimit,
      chunkSize: chunk,
    );
  }

  http.Response json(Object? body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  http.Response apiError(String summary) =>
      json({'error_summary': summary, 'error': <String, Object?>{}}, 409);

  test('lists every file, following the cursor, with folder case', () async {
    answer = (c) => switch (c.endpoint) {
      'files/list_folder' => json({
        'entries': [
          {
            '.tag': 'folder',
            'name': 'Encore Sync',
            'path_lower': '/encore sync',
            'path_display': '/Encore Sync',
          },
          {
            '.tag': 'folder',
            'name': 'Scores',
            'path_lower': '/encore sync/scores',
            'path_display': '/encore sync/Scores',
          },
        ],
        'cursor': 'c1',
        'has_more': true,
      }),
      'files/list_folder/continue' => json({
        'entries': [
          {
            '.tag': 'file',
            'name': 'Clair (3f).pdf',
            'path_lower': '/encore sync/scores/clair (3f).pdf',
            'path_display': '/encore sync/scores/Clair (3f).pdf',
            'rev': 'a1',
            'size': 1200,
            'server_modified': '2026-12-01T10:00:00Z',
          },
          {
            '.tag': 'file',
            'name': 'library.json',
            'path_lower': '/encore sync/library.json',
            'path_display': '/Encore Sync/library.json',
            'rev': 'b2',
            'size': 10,
          },
          {'.tag': 'deleted', 'name': 'x', 'path_lower': '/encore sync/x'},
        ],
        'cursor': 'c2',
        'has_more': false,
      }),
      _ => throw StateError(c.endpoint),
    };
    final items = await drive().listAll();
    expect(calls.first.arg, containsPair('path', '/Encore Sync'));
    expect(calls.first.arg, containsPair('recursive', true));
    expect(calls[1].arg, {'cursor': 'c1'});
    expect(items.map((i) => i.path), ['Scores/Clair (3f).pdf', 'library.json']);
    expect(items.first.rev, 'a1');
    expect(items.first.size, 1200);
    expect(items.first.modified, DateTime.utc(2026, 12, 1, 10));
  });

  test('a missing folder is reported', () async {
    answer = (c) => apiError('path/not_found/..');
    await expectLater(
      drive().listAll(),
      throwsA(
        isA<DriveError>().having(
          (e) => e.problem,
          'problem',
          DriveProblem.missingFolder,
        ),
      ),
    );
  });

  test('prepare makes the folder, or finds it there', () async {
    answer = (c) => json({'metadata': <String, Object?>{}});
    expect(await drive().prepare(), isTrue);
    expect(calls.single.arg, {'path': '/Encore Sync', 'autorename': false});
    answer = (c) => apiError('path/conflict/folder/..');
    expect(await drive().prepare(), isFalse);
  });

  test('a conditional write sends the rev and returns the new one', () async {
    answer = (c) => json({'rev': 'r2'});
    final rev = await drive().write(
      'library.json',
      Uint8List.fromList(utf8.encode('{}')),
      ifRev: 'r1',
    );
    expect(rev, 'r2');
    final c = calls.single;
    expect(c.endpoint, 'files/upload');
    expect(c.arg['path'], '/Encore Sync/library.json');
    expect(c.arg['mode'], {'.tag': 'update', 'update': 'r1'});
    expect(c.arg['autorename'], false);
    expect(c.arg['strict_conflict'], true);
    expect(utf8.decode(c.body), '{}');
  });

  test('a write that finds a changed file is a conflict', () async {
    answer = (c) => apiError('path/conflict/file/..');
    await expectLater(
      drive().write('library.json', Uint8List(1), ifRev: 'r1'),
      throwsA(isA<DriveConflict>()),
    );
    await expectLater(
      drive().write('library.json', Uint8List(1), ifRev: ''),
      throwsA(isA<DriveConflict>()),
    );
    expect(calls.last.arg['mode'], 'add');
  });

  test('uploads a small file in one request', () async {
    final f = File('${tmp.path}/a.pdf')..writeAsBytesSync([1, 2, 3]);
    answer = (c) => json({'rev': 'u1'});
    expect(await drive().upload('scores/a.pdf', f), 'u1');
    expect(calls.single.endpoint, 'files/upload');
    expect(calls.single.arg['mode'], 'overwrite');
    expect(calls.single.body, [1, 2, 3]);
  });

  test('uploads a large file in a session, chunk by chunk', () async {
    final f = File('${tmp.path}/big.pdf')
      ..writeAsBytesSync(List.generate(10, (i) => i));
    answer = (c) => switch (c.endpoint) {
      'files/upload_session/start' => json({'session_id': 's1'}),
      'files/upload_session/append_v2' => json(null),
      'files/upload_session/finish' => json({'rev': 'big1'}),
      _ => throw StateError(c.endpoint),
    };
    expect(await drive(singleUploadLimit: 5).upload('big.pdf', f), 'big1');
    expect(calls.map((c) => c.endpoint), [
      'files/upload_session/start',
      'files/upload_session/append_v2',
      'files/upload_session/finish',
    ]);
    expect(calls[0].body, [0, 1, 2, 3]);
    expect(calls[1].body, [4, 5, 6, 7]);
    expect(calls[1].arg['cursor'], {'session_id': 's1', 'offset': 4});
    expect(calls[2].body, [8, 9]);
    expect(calls[2].arg['cursor'], {'session_id': 's1', 'offset': 8});
    expect((calls[2].arg['commit'] as Map)['path'], '/Encore Sync/big.pdf');
  });

  test('reads and downloads a file', () async {
    answer = (c) => http.Response.bytes(
      [7, 8, 9],
      200,
      headers: {
        'dropbox-api-result': DropboxApi.headerJson({
          'name': 'Café.pdf',
          'rev': 'd1',
        }),
      },
    );
    final got = await drive().read('Café.pdf');
    expect(got!.bytes, [7, 8, 9]);
    expect(got.rev, 'd1');
    expect(calls.single.arg['path'], '/Encore Sync/Café.pdf');

    final dest = File('${tmp.path}/out.pdf');
    await drive().download('Café.pdf', dest);
    expect(dest.readAsBytesSync(), [7, 8, 9]);
  });

  test('a missing file reads as null', () async {
    answer = (c) => apiError('path/not_found/');
    expect(await drive().read('nope.json'), isNull);
    expect(await drive().stat('nope.json'), isNull);
  });

  test('deleting a missing file is fine', () async {
    answer = (c) => apiError('path_lookup/not_found/..');
    await drive().delete('gone.pdf');
    expect(calls.single.endpoint, 'files/delete_v2');
  });

  test('move replaces a file already at the target', () async {
    var moves = 0;
    answer = (c) => switch (c.endpoint) {
      'files/move_v2' when moves++ == 0 => apiError('to/conflict/file/..'),
      _ => json({'metadata': <String, Object?>{}}),
    };
    await drive().move('a.pdf', 'b.pdf');
    expect(calls.map((c) => c.endpoint), [
      'files/move_v2',
      'files/delete_v2',
      'files/move_v2',
    ]);
  });

  test('a move that only changes the case leaves the file alone', () async {
    await drive().move('scores/nocturne.pdf', 'scores/Nocturne.pdf');
    expect(calls, isEmpty);
  });

  test('401 renews the token once, then gives up', () async {
    answer = (c) =>
        http.Response('{"error_summary": "expired_access_token/"}', 401);
    await expectLater(
      drive().stat('library.json'),
      throwsA(
        isA<DriveError>().having(
          (e) => e.problem,
          'problem',
          DriveProblem.auth,
        ),
      ),
    );
    expect(calls.map((c) => c.endpoint), [
      'files/get_metadata',
      'token',
      'files/get_metadata',
    ]);
  });

  test('401 then success uses the renewed token', () async {
    var n = 0;
    answer = (c) => n++ == 0
        ? http.Response('', 401)
        : json({'.tag': 'file', 'name': 'library.json', 'rev': 'x'});
    final item = await drive().stat('library.json');
    expect(item!.rev, 'x');
    expect(await tokens.accessToken(), 'new');
  });

  test('retries a 429 and a 5xx before giving up', () async {
    var n = 0;
    answer = (c) => switch (n++) {
      0 => http.Response('', 429, headers: {'retry-after': '0'}),
      1 => http.Response('', 503),
      _ => json({'.tag': 'file', 'name': 'a', 'rev': 'ok'}),
    };
    expect((await drive().stat('a'))!.rev, 'ok');
    answer = (c) => http.Response('', 500);
    await expectLater(
      drive().stat('a'),
      throwsA(isA<DriveError>().having((e) => e.status, 'status', 500)),
    );
  });

  test('a full account is reported', () async {
    answer = (c) => apiError('path/insufficient_space/..');
    await expectLater(
      drive().write('a.json', Uint8List(1)),
      throwsA(
        isA<DriveError>().having(
          (e) => e.problem,
          'problem',
          DriveProblem.full,
        ),
      ),
    );
  });
}
