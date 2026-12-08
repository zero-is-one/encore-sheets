import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/import/cloud/oauth/oauth.dart';
import 'package:encore_sheets/features/sync/cloud/onedrive_sync_drive.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Hands out "t1", then "t2" after each forced refresh.
class FakeTokens implements OAuthTokenStore {
  int refreshes = 0;

  @override
  Future<String> accessToken({bool forceRefresh = false}) async {
    if (forceRefresh) refreshes++;
    return 't${refreshes + 1}';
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
  late FakeTokens tokens;
  late List<http.Request> requests;

  OneDriveSyncDrive drive(Future<http.Response> Function(http.Request) h) =>
      OneDriveSyncDrive(
        tokens: tokens,
        folder: '/Encore Sync',
        client: MockClient((r) {
          requests.add(r);
          return h(r);
        }),
        sleep: (_) async {},
      );

  setUp(() {
    tokens = FakeTokens();
    requests = [];
  });

  test('lists every file, following pages and sub-folders', () async {
    final d = drive((r) async {
      final u = r.url.toString();
      if (u.startsWith('$_graph:/Encore%20Sync:/children')) {
        return _json({
          'value': [
            {
              'name': 'library.json',
              'size': 12,
              'eTag': '"e1"',
              'lastModifiedDateTime': '2026-12-01T10:00:00Z',
              'file': <String, Object?>{},
            },
          ],
          '@odata.nextLink': 'https://graph.microsoft.com/v1.0/next?page=2',
        });
      }
      if (u == 'https://graph.microsoft.com/v1.0/next?page=2') {
        return _json({
          'value': [
            {
              'name': 'scores',
              'folder': {'childCount': 1},
            },
          ],
        });
      }
      if (u.startsWith('$_graph:/Encore%20Sync/scores:/children')) {
        return _json({
          'value': [
            {
              'name': 'Étude (3f).pdf',
              'size': 99,
              'eTag': '"e2"',
              'file': <String, Object?>{},
            },
          ],
        });
      }
      return http.Response('', 404);
    });

    final all = await d.listAll();
    expect(all.map((i) => i.path), ['library.json', 'scores/Étude (3f).pdf']);
    expect(all.first.rev, '"e1"');
    expect(all.first.size, 12);
    expect(all.first.modified, DateTime.utc(2026, 12, 1, 10));
    expect(requests.first.headers['Authorization'], 'Bearer t1');
  });

  test('a conditional write sends If-Match and returns the new eTag', () async {
    final d = drive((r) async => _json({'eTag': '"e2"'}));
    final rev = await d.write(
      'library.json',
      Uint8List.fromList([1, 2, 3]),
      ifRev: '"e1"',
    );
    expect(rev, '"e2"');
    final r = requests.single;
    expect(r.method, 'PUT');
    expect(r.url.path, endsWith(':/Encore%20Sync/library.json:/content'));
    expect(
      r.url.queryParameters['@microsoft.graph.conflictBehavior'],
      'replace',
    );
    expect(r.headers['If-Match'], '"e1"');
    expect(r.bodyBytes, [1, 2, 3]);
  });

  test('a write over a changed file is a conflict', () async {
    final d = drive(
      (r) async => _json({
        'error': {'code': 'notAllowed'},
      }, 412),
    );
    expect(
      () => d.write('library.json', Uint8List(1), ifRev: '"old"'),
      throwsA(isA<DriveConflict>()),
    );
  });

  test('a create-only write fails when the file exists', () async {
    final d = drive(
      (r) async => _json({
        'error': {'code': 'nameAlreadyExists'},
      }, 409),
    );
    await expectLater(
      d.write('library.json', Uint8List(1), ifRev: ''),
      throwsA(isA<DriveConflict>()),
    );
    expect(
      requests.single.url.queryParameters['@microsoft.graph.conflictBehavior'],
      'fail',
    );
    expect(requests.single.headers.containsKey('If-Match'), isFalse);
  });

  test('a large file goes up in 320 KiB-multiple slices', () async {
    final tmp = await Directory.systemTemp.createTemp('onedrive_up');
    addTearDown(() => tmp.delete(recursive: true));
    const total = OneDriveSyncDrive.sliceSize + 1000;
    final file = File('${tmp.path}/big.pdf')
      ..writeAsBytesSync(List.generate(total, (i) => i % 251));
    expect(total, greaterThan(OneDriveSyncDrive.simpleLimit));
    expect(OneDriveSyncDrive.sliceSize % (320 * 1024), 0);

    final received = <int>[];
    final d = drive((r) async {
      if (r.url.path.endsWith(':/createUploadSession')) {
        return _json({'uploadUrl': 'https://up.example.com/session/1'});
      }
      if (r.url.host == 'up.example.com') {
        expect(r.headers.containsKey('Authorization'), isFalse);
        received.addAll(r.bodyBytes);
        return received.length < total
            ? _json({
                'nextExpectedRanges': ['${received.length}-'],
              }, 202)
            : _json({'eTag': '"big"'}, 201);
      }
      return http.Response('', 404);
    });

    expect(await d.upload('scores/big.pdf', file), '"big"');
    final slices = requests.where((r) => r.url.host == 'up.example.com');
    expect(slices.map((r) => r.headers['Content-Range']), [
      'bytes 0-${OneDriveSyncDrive.sliceSize - 1}/$total',
      'bytes ${OneDriveSyncDrive.sliceSize}-${total - 1}/$total',
    ]);
    expect(received, file.readAsBytesSync());
  });

  test('downloads through the download link, without the token', () async {
    final tmp = await Directory.systemTemp.createTemp('onedrive_down');
    addTearDown(() => tmp.delete(recursive: true));
    final d = drive((r) async {
      if (r.url.host == 'dl.example.com') {
        expect(r.headers.containsKey('Authorization'), isFalse);
        return http.Response.bytes([7, 8, 9], 200);
      }
      return _json({
        'eTag': '"e9"',
        'file': <String, Object?>{},
        '@microsoft.graph.downloadUrl': 'https://dl.example.com/f?x=1',
      });
    });

    final dest = File('${tmp.path}/a.pdf');
    await d.download('scores/a.pdf', dest);
    expect(dest.readAsBytesSync(), [7, 8, 9]);
    final read = await d.read('scores/a.pdf');
    expect(read!.bytes, [7, 8, 9]);
    expect(read.rev, '"e9"');
  });

  test('stat and read of a missing file are null', () async {
    final d = drive((r) async => http.Response('', 404));
    expect(await d.stat('nope.json'), isNull);
    expect(await d.read('nope.json'), isNull);
  });

  test('deleting a missing file is fine', () async {
    final d = drive((r) async => http.Response('', 404));
    await d.delete('gone.pdf');
    expect(requests.single.method, 'DELETE');
  });

  test('moves into another folder by its id, replacing', () async {
    final d = drive((r) async {
      if (r.method == 'POST') return _json(<String, Object?>{}, 409);
      if (r.method == 'GET') {
        return _json({'id': 'TRASH', 'folder': <String, Object?>{}});
      }
      return _json({'id': 'X', 'eTag': '"m"'});
    });

    await d.move('scores/a.pdf', 'trash/a (2).pdf');
    final patch = requests.last;
    expect(patch.method, 'PATCH');
    expect(patch.url.path, endsWith(':/Encore%20Sync/scores/a.pdf'));
    expect(
      patch.url.queryParameters['@microsoft.graph.conflictBehavior'],
      'replace',
    );
    expect(jsonDecode(patch.body), {
      'name': 'a (2).pdf',
      'parentReference': {'id': 'TRASH'},
    });
  });

  test('a rename in place sends only the name', () async {
    final d = drive((r) async => _json({'id': 'X'}));
    await d.move('scores/a.pdf', 'scores/b.pdf');
    expect(requests.single.method, 'PATCH');
    expect(jsonDecode(requests.single.body), {'name': 'b.pdf'});
  });

  test('prepare makes the folder when it is missing', () async {
    final d = drive((r) async {
      if (r.method == 'GET') return http.Response('', 404);
      return _json({'id': 'F'}, 201);
    });
    expect(await d.prepare(), isTrue);
    final post = requests.last;
    expect(post.url.toString(), '$_graph/children');
    expect((jsonDecode(post.body) as Map)['name'], 'Encore Sync');
  });

  test('prepare finds an existing folder', () async {
    final d = drive(
      (r) async => _json({'id': 'F', 'folder': <String, Object?>{}}),
    );
    expect(await d.prepare(), isFalse);
  });

  test('401 renews the token once, then is an auth error', () async {
    final d = drive((r) async => http.Response('', 401));
    await expectLater(
      d.stat('library.json'),
      throwsA(
        isA<DriveError>().having(
          (e) => e.problem,
          'problem',
          DriveProblem.auth,
        ),
      ),
    );
    expect(tokens.refreshes, 1);
    expect(requests.map((r) => r.headers['Authorization']), [
      'Bearer t1',
      'Bearer t2',
    ]);
  });

  test('throttling is retried, then succeeds', () async {
    var calls = 0;
    final d = drive((r) async {
      if (++calls < 3) {
        return http.Response('', 429, headers: {'retry-after': '1'});
      }
      return _json({'eTag': '"e"', 'file': <String, Object?>{}, 'size': 1});
    });
    expect((await d.stat('a.pdf'))!.rev, '"e"');
    expect(calls, 3);
  });

  test('a full drive is reported', () async {
    final d = drive(
      (r) async => _json({
        'error': {'code': 'quotaLimitReached'},
      }, 507),
    );
    await expectLater(
      d.write('a.json', Uint8List(1)),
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
