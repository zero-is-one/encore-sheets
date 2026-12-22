import 'dart:convert';

import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/nextcloud/nextcloud_login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A Nextcloud at cloud.example.com/nc/ whose user grants access after
/// [pendingPolls] polls. Its user "anna@example.com" has the id "anna".
MockClient _server({int pendingPolls = 2, List<http.Request>? seen}) {
  var polls = 0;
  return MockClient((r) async {
    seen?.add(r);
    final path = r.url.path;
    if (path == '/nc/index.php/login/v2' && r.method == 'POST') {
      return http.Response(
        jsonEncode({
          'poll': {
            'token': 'tok123',
            'endpoint': 'https://cloud.example.com/nc/login/v2/poll',
          },
          'login': 'https://cloud.example.com/nc/login/v2/flow/abc',
        }),
        200,
      );
    }
    if (path == '/nc/login/v2/poll') {
      if (r.bodyFields['token'] != 'tok123') return http.Response('', 403);
      if (polls++ < pendingPolls) return http.Response('', 404);
      return http.Response(
        jsonEncode({
          'server': 'https://cloud.example.com/nc',
          'loginName': 'anna@example.com',
          'appPassword': 'app-pass-xyz',
        }),
        200,
      );
    }
    if (path == '/nc/ocs/v1.php/cloud/user') {
      final auth = r.headers['Authorization'] ?? '';
      final expected = base64.encode(
        utf8.encode('anna@example.com:app-pass-xyz'),
      );
      if (auth != 'Basic $expected' || r.headers['OCS-APIRequest'] != 'true') {
        return http.Response('', 401);
      }
      return http.Response(
        jsonEncode({
          'ocs': {
            'data': {'id': 'anna', 'display-name': 'Anna Ries'},
          },
        }),
        200,
      );
    }
    return http.Response('', 404);
  });
}

void main() {
  test(
    'signs in through the browser page and finds the files folder',
    () async {
      final seen = <http.Request>[];
      final signIn = NextcloudSignIn(
        client: _server(seen: seen),
        interval: Duration.zero,
      );

      final (:page, :endpoint, :token) = await signIn.start(
        'cloud.example.com/nc',
      );
      expect(page, Uri.parse('https://cloud.example.com/nc/login/v2/flow/abc'));
      expect(seen.first.headers['User-Agent'], 'Encore Sheets');

      final login = await signIn.poll(endpoint, token);
      expect(login.loginName, 'anna@example.com');
      expect(login.appPassword, 'app-pass-xyz');
      // The folder is named by the user id, not the login name.
      expect(
        login.dav,
        Uri.parse('https://cloud.example.com/nc/remote.php/dav/files/anna/'),
      );
      expect(login.name, 'Anna Ries (cloud.example.com)');
    },
  );

  test('stops polling when cancelled', () async {
    final signIn = NextcloudSignIn(
      client: _server(pendingPolls: 1000),
      interval: const Duration(milliseconds: 5),
    );
    final (:page, :endpoint, :token) = await signIn.start(
      'https://cloud.example.com/nc/',
    );
    final waiting = signIn.poll(endpoint, token);
    signIn.cancel();
    await expectLater(waiting, throwsA(isA<NextcloudCancelled>()));
  });

  test('gives up when the page expires', () async {
    final signIn = NextcloudSignIn(
      client: _server(pendingPolls: 1000),
      interval: const Duration(milliseconds: 5),
      timeout: const Duration(milliseconds: 30),
    );
    final (:page, :endpoint, :token) = await signIn.start(
      'cloud.example.com/nc',
    );
    await expectLater(
      signIn.poll(endpoint, token),
      throwsA(isA<NextcloudCancelled>()),
    );
  });

  test('says when the address is not a Nextcloud', () async {
    final signIn = NextcloudSignIn(
      client: MockClient((_) async => http.Response('<html></html>', 200)),
    );
    await expectLater(
      signIn.start('example.com'),
      throwsA(
        isA<CloudError>().having(
          (e) => e.problem,
          'problem',
          CloudProblem.notNextcloud,
        ),
      ),
    );
    final missing = NextcloudSignIn(
      client: MockClient((_) async => http.Response('', 404)),
    );
    await expectLater(
      missing.start('example.com'),
      throwsA(
        isA<CloudError>().having(
          (e) => e.problem,
          'problem',
          CloudProblem.notNextcloud,
        ),
      ),
    );
  });

  test('falls back to the login name when the user lookup fails', () async {
    final signIn = NextcloudSignIn(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/login/v2')) {
          return http.Response(
            jsonEncode({
              'poll': {
                'token': 't',
                'endpoint': 'https://nc.example.org/login/v2/poll',
              },
              'login': 'https://nc.example.org/login/v2/flow/x',
            }),
            200,
          );
        }
        if (r.url.path.endsWith('/poll')) {
          return http.Response(
            jsonEncode({
              'server': 'https://nc.example.org',
              'loginName': 'bob',
              'appPassword': 'p',
            }),
            200,
          );
        }
        return http.Response('', 500);
      }),
    );
    final (:page, :endpoint, :token) = await signIn.start('nc.example.org');
    final login = await signIn.poll(endpoint, token);
    expect(
      login.dav,
      Uri.parse('https://nc.example.org/remote.php/dav/files/bob/'),
    );
    expect(login.name, 'bob@nc.example.org');
  });

  test('keeps asking when a request fails on the way', () async {
    final server = _server(pendingPolls: 0);
    var polls = 0;
    final signIn = NextcloudSignIn(
      client: MockClient((r) async {
        if (r.url.path != '/nc/login/v2/poll') {
          return http.Response.fromStream(await server.send(r));
        }
        return switch (polls++) {
          0 => throw http.ClientException('Connection abort'),
          1 => http.Response('', 503),
          _ => http.Response.fromStream(
            await server.send(
              http.Request('POST', r.url)..bodyFields = r.bodyFields,
            ),
          ),
        };
      }),
      interval: Duration.zero,
    );
    final login = await signIn.poll(
      Uri.parse('https://cloud.example.com/nc/login/v2/poll'),
      'tok123',
    );
    expect(polls, 3);
    expect(login.appPassword, 'app-pass-xyz');
  });

  test('stops when the server refuses', () async {
    final signIn = NextcloudSignIn(client: _server(), interval: Duration.zero);
    await expectLater(
      signIn.poll(
        Uri.parse('https://cloud.example.com/nc/login/v2/poll'),
        'wrong',
      ),
      throwsA(isA<CloudError>().having((e) => e.status, 'status', 403)),
    );
  });
}
