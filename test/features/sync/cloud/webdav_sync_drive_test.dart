import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:encore_sheets/features/sync/cloud/webdav_sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A server that keeps one file, with [etag] as its ETag (null: it has
/// none).
class _Server {
  _Server({this.etag});

  final String? Function(int version)? etag;
  Uint8List? file;
  int version = 0;

  Map<String, String> get _headers => {'etag': ?etag?.call(version)};

  WebDavSyncDrive drive() => WebDavSyncDrive(
    server: 'https://nas.example/dav',
    folder: '/Encore',
    client: MockClient((r) async {
      switch (r.method) {
        case 'GET':
          final f = file;
          return f == null
              ? http.Response('', 404)
              : http.Response.bytes(f, 200, headers: _headers);
        case 'PUT':
          final only = r.headers['If-Match'];
          final now = etag?.call(version);
          if ((r.headers['If-None-Match'] == '*' && file != null) ||
              (only != null && (only != now || only.startsWith('W/')))) {
            return http.Response('', 412);
          }
          file = r.bodyBytes;
          version++;
          return http.Response('', 201, headers: _headers);
      }
      return http.Response('', 404);
    }),
  );
}

void main() {
  Uint8List text(String s) => Uint8List.fromList(s.codeUnits);

  test('a new folder is made below the server\'s address', () async {
    const root = '/remote.php/dav/files/ann/';
    final folders = {root};
    final client = MockClient((r) async {
      final path = r.url.path;
      if (!path.startsWith(root)) return http.Response('', 404);
      switch (r.method) {
        case 'PROPFIND':
          return http.Response('', folders.contains(path) ? 207 : 404);
        case 'MKCOL':
          if (folders.contains(path)) return http.Response('', 405);
          final up = path.substring(
            0,
            path.lastIndexOf('/', path.length - 2) + 1,
          );
          if (!folders.contains(up)) return http.Response('', 409);
          folders.add(path);
      }
      return http.Response('', 201);
    });
    WebDavSyncDrive drive() => WebDavSyncDrive(
      server: 'https://cloud.example/remote.php/dav/files/ann',
      folder: '/Music/Encore',
      client: client,
    );
    expect(await drive().prepare(), isTrue);
    expect(folders, {root, '${root}Music/', '${root}Music/Encore/'});
    expect(await drive().prepare(), isFalse);
    await drive().write('scores/a.pdf', text('a'));
    expect(folders, contains('${root}Music/Encore/scores/'));
  });

  test('a refused file isn\'t an expired sign-in', () async {
    var status = 403;
    final drive = WebDavSyncDrive(
      server: 'https://nas.example/dav',
      folder: '/Encore',
      client: MockClient((r) async => http.Response('', status)),
    );
    Matcher fails(DriveProblem p) =>
        throwsA(isA<DriveError>().having((e) => e.problem, 'problem', p));
    await expectLater(
      drive.write('a.pdf', text('a')),
      fails(DriveProblem.status),
    );
    await expectLater(drive.prepare(), fails(DriveProblem.status));
    await expectLater(
      drive.write('scores/a.pdf', text('a')),
      fails(DriveProblem.cantMakeFolder),
    );
    status = 401;
    await expectLater(
      drive.write('a.pdf', text('a')),
      fails(DriveProblem.auth),
    );
    await expectLater(drive.prepare(), fails(DriveProblem.auth));
  });

  test('a connection lost halfway an answer is being offline', () async {
    final tmp = Directory.systemTemp.createTempSync('encore-dav-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final drive = WebDavSyncDrive(
      server: 'https://nas.example/dav',
      folder: '/Encore',
      client: MockClient.streaming((r, _) async {
        Stream<List<int>> body() async* {
          yield [1, 2, 3];
          throw http.ClientException('Connection closed', r.url);
        }

        return http.StreamedResponse(body(), 200);
      }),
    );
    final offline = throwsA(
      isA<DriveError>().having(
        (e) => e.problem,
        'problem',
        DriveProblem.unreachable,
      ),
    );
    await expectLater(drive.read('library.json'), offline);
    await expectLater(drive.download('a.pdf', File('${tmp.path}/a')), offline);
  });

  for (final (name, etag) in <(String, String? Function(int)?)>[
    ('without ETags', null),
    ('with weak ETags', (v) => 'W/"$v"'),
    ('with ETags', (v) => '"$v"'),
  ]) {
    test('a server $name: writes go on, others\' are not lost', () async {
      final server = _Server(etag: etag);
      final a = server.drive();
      final b = server.drive();
      var rev = await a.write('library.json', text('one'), ifRev: '');
      // There now: it can't be made again.
      await expectLater(
        b.write('library.json', text('new'), ifRev: ''),
        throwsA(isA<DriveConflict>()),
      );
      rev = await a.write('library.json', text('two'), ifRev: rev);
      final seen = (await b.read('library.json'))!;
      expect(seen.bytes, text('two'));
      expect(seen.rev, isNotEmpty);
      await b.write('library.json', text('three'), ifRev: seen.rev);
      await expectLater(
        a.write('library.json', text('four'), ifRev: rev),
        throwsA(isA<DriveConflict>()),
      );
      expect(server.file, text('three'));
    });
  }
}
