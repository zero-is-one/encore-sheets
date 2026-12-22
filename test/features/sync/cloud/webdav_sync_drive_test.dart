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
