import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/webdav_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A Nextcloud-style answer for `/dav/Scores/`: itself, a sub-folder, a
/// PDF, an image and a file the importer can't read.
const _listing = '''<?xml version="1.0"?>
<d:multistatus xmlns:d="DAV:" xmlns:oc="http://owncloud.org/ns">
  <d:response>
    <d:href>/dav/Scores/</d:href>
    <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>
    <d:status>HTTP/1.1 200 OK</d:status></d:propstat>
  </d:response>
  <d:response>
    <d:href>/dav/Scores/Bach%20Suites</d:href>
    <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>
    <d:status>HTTP/1.1 200 OK</d:status></d:propstat>
  </d:response>
  <d:response>
    <d:href>/dav/Scores/%C3%89tude.PDF</d:href>
    <d:propstat><d:prop><d:resourcetype/>
      <d:getcontentlength>2048</d:getcontentlength>
      <d:getlastmodified>Tue, 01 Dec 2026 10:00:00 GMT</d:getlastmodified>
    </d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat>
  </d:response>
  <d:response>
    <D:href xmlns:D="DAV:">https://cloud.example.com/dav/Scores/cover.jpg</D:href>
    <d:propstat><d:prop><d:resourcetype/></d:prop>
    <d:status>HTTP/1.1 200 OK</d:status></d:propstat>
  </d:response>
  <d:response>
    <d:href>/dav/Scores/notes.xlsx</d:href>
    <d:propstat><d:prop><d:resourcetype/></d:prop>
    <d:status>HTTP/1.1 200 OK</d:status></d:propstat>
  </d:response>
</d:multistatus>''';

void main() {
  group('address', () {
    test('adds https and a closing slash', () {
      expect(
        WebDavDrive.address(' cloud.example.com/dav ').toString(),
        'https://cloud.example.com/dav/',
      );
      expect(
        WebDavDrive.address('http://nas.local:5005/').toString(),
        'http://nas.local:5005/',
      );
    });

    test('rejects an empty or non-web address', () {
      Matcher fails(CloudProblem p) =>
          throwsA(isA<CloudError>().having((e) => e.problem, 'problem', p));
      expect(() => WebDavDrive.address('  '), fails(CloudProblem.noServer));
      expect(
        () => WebDavDrive.address('ftp://nas.local'),
        fails(CloudProblem.badAddress),
      );
    });
  });

  test('lists folders first, then importable files, without itself', () async {
    final requests = <http.Request>[];
    final drive = WebDavDrive(
      server: 'https://cloud.example.com/dav',
      user: 'anna',
      password: 'pw',
      client: MockClient((r) async {
        requests.add(r);
        return http.Response(_listing, 207);
      }),
    );
    final entries = await drive.list(
      const CloudEntry(
        id: 'https://cloud.example.com/dav/Scores/',
        name: 'Scores',
        folder: true,
      ),
    );

    expect(entries.map((e) => e.name), [
      'Bach Suites',
      'cover.jpg',
      'Étude.PDF',
    ]);
    expect(entries.first.folder, isTrue);
    expect(
      entries.first.id,
      'https://cloud.example.com/dav/Scores/Bach%20Suites/',
    );
    final pdf = entries.last;
    expect(pdf.size, 2048);
    expect(pdf.modified, DateTime.utc(2026, 12, 1, 10));

    final r = requests.single;
    expect(r.method, 'PROPFIND');
    expect(r.headers['Depth'], '1');
    expect(
      r.headers['Authorization'],
      'Basic ${base64.encode(utf8.encode('anna:pw'))}',
    );
  });

  test(
    'leaves itself out when the server encodes its address otherwise',
    () async {
      final drive = WebDavDrive(
        server: 'https://cloud.example.com/dav/anna@example.com',
        user: 'anna',
        password: 'pw',
        client: MockClient(
          (_) async => http.Response(
            _listing.replaceAll('/dav/Scores/', '/dav/anna%40example.com/'),
            207,
          ),
        ),
      );
      final entries = await drive.list(null);
      expect(entries.where((e) => e.folder).map((e) => e.name), [
        'Bach Suites',
      ]);
    },
  );

  test('explains a refused login and a plain web page', () async {
    Future<CloudProblem?> problem(http.Response answer) async {
      try {
        await WebDavDrive(
          server: 'cloud.example.com',
          client: MockClient((_) async => answer),
        ).check();
        return null;
      } on CloudError catch (e) {
        return e.problem;
      }
    }

    expect(await problem(http.Response('', 401)), CloudProblem.badLogin);
    expect(
      await problem(http.Response('<html/>', 200)),
      CloudProblem.notFolder,
    );
    expect(await problem(http.Response('', 500)), CloudProblem.status);
    expect(await problem(http.Response(_listing, 207)), isNull);
  });

  test('downloads a file with GET', () async {
    final drive = WebDavDrive(
      server: 'cloud.example.com',
      client: MockClient((r) async {
        expect(r.method, 'GET');
        return http.Response.bytes([1, 2, 3], 200);
      }),
    );
    final bytes = await drive.download(
      const CloudEntry(id: 'https://cloud.example.com/a.pdf', name: 'a.pdf'),
    );
    expect(bytes, [1, 2, 3]);
  });

  group('listings', () {
    List<CloudEntry> parse(String href) => WebDavDrive.parseMultistatus(
      '<d:multistatus xmlns:d="DAV:"><d:response><d:href>$href</d:href>'
      '<d:propstat><d:prop><d:resourcetype/></d:prop></d:propstat>'
      '</d:response></d:multistatus>',
      Uri.parse('https://nas.example:8443/dav/'),
    );

    test('Latin-1 names are read, and keep their address', () {
      final e = parse('/dav/%C9tude%20+1.pdf').single;
      expect(e.name, 'Étude +1.pdf');
      expect(e.id, 'https://nas.example:8443/dav/%C9tude%20+1.pdf');
    });

    test('entries stay on the account’s server', () {
      for (final href in [
        'http://nas.example/dav/a.pdf',
        'https://elsewhere.example/dav/a.pdf',
        '//elsewhere.example/dav/a.pdf',
        '/dav/a.pdf',
        'a.pdf',
      ]) {
        expect(parse(href).single.id, 'https://nas.example:8443/dav/a.pdf');
      }
    });
  });

  test('the login goes to no other server', () async {
    final seen = <(String, bool)>[];
    final drive = WebDavDrive(
      server: 'https://nas.example/dav',
      user: 'anna',
      password: 'pw',
      client: MockClient((r) async {
        seen.add(('${r.url}', r.headers.containsKey('Authorization')));
        expect(r.followRedirects, isFalse);
        return switch (r.url.path) {
          '/dav/a.pdf' => http.Response(
            '',
            302,
            headers: {'location': '/dav/b.pdf'},
          ),
          '/dav/b.pdf' => http.Response(
            '',
            307,
            headers: {'location': 'https://files.example/c.pdf'},
          ),
          _ => http.Response.bytes([1, 2], 200),
        };
      }),
    );
    final bytes = await drive.download(
      const CloudEntry(id: 'https://nas.example/dav/a.pdf', name: 'a.pdf'),
    );
    expect(bytes, [1, 2]);
    await drive.download(
      const CloudEntry(id: 'http://nas.example/dav/d.pdf', name: 'd.pdf'),
    );
    expect(seen, [
      ('https://nas.example/dav/a.pdf', true),
      ('https://nas.example/dav/b.pdf', true),
      ('https://files.example/c.pdf', false),
      ('http://nas.example/dav/d.pdf', false),
    ]);
  });

  test('a cloud name with a slash stays whole', () {
    for (final name in ['Bach/Busoni.pdf', r'Bach\Busoni.pdf']) {
      expect(cloudFile(name, Uint8List(1)).name, 'Bach_Busoni.pdf');
    }
  });
}
