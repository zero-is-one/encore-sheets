import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../cloud_drive.dart';
import '../webdav_drive.dart';

/// A Nextcloud sign-in's result: where its files are and how to log in.
class NextcloudLogin {
  const NextcloudLogin({
    required this.dav,
    required this.loginName,
    required this.appPassword,
    required this.name,
  });

  /// The user's WebDAV folder (`…/remote.php/dav/files/<user id>/`).
  final Uri dav;

  /// What the app password logs in with.
  final String loginName;

  /// A password Nextcloud made for this app alone (the user can revoke it
  /// in their security settings).
  final String appPassword;

  /// How the account is listed: "Display name (cloud.example.com)", or the
  /// login and host.
  final String name;
}

/// Nextcloud's Login Flow v2: the server opens a sign-in page for the
/// browser, and Encore asks every [interval] whether it's done. The user
/// signs in on their own server, so Encore never sees their password; it
/// gets an app password of its own.
/// https://docs.nextcloud.com/server/latest/developer_manual/client_apis/LoginFlow/
class NextcloudSignIn {
  NextcloudSignIn({
    this.client,
    this.interval = const Duration(seconds: 2),
    this.timeout = const Duration(minutes: 20),
  });

  final http.Client? client;
  final Duration interval;

  /// Nextcloud lets a sign-in page live 20 minutes.
  final Duration timeout;

  /// Shown in the user's Nextcloud as the device that signed in.
  static const userAgent = 'Encore Sheets';

  bool _cancelled = false;

  /// Stops [poll] (it then throws [NextcloudCancelled]).
  void cancel() => _cancelled = true;

  /// Asks [server] (as typed) to start a sign-in. Returns the page to open
  /// in the browser and what [poll] needs. Throws a [CloudError].
  Future<({Uri page, Uri endpoint, String token})> start(String server) async {
    final base = WebDavDrive.address(server);
    final r = await _post(base.resolve('index.php/login/v2'), const {});
    if (r.statusCode == 404 || r.statusCode == 405) {
      // Not a Nextcloud (or one older than version 16).
      throw const CloudError(CloudProblem.notNextcloud);
    }
    if (r.statusCode >= 300) {
      throw CloudError(CloudProblem.status, status: r.statusCode);
    }
    try {
      final j = (jsonDecode(r.body) as Map).cast<String, Object?>();
      final poll = (j['poll'] as Map).cast<String, Object?>();
      return (
        page: Uri.parse(j['login'] as String),
        endpoint: Uri.parse(poll['endpoint'] as String),
        token: poll['token'] as String,
      );
    } on Object {
      throw const CloudError(CloudProblem.notNextcloud);
    }
  }

  /// Waits until the user has granted access in the browser. Throws
  /// [NextcloudCancelled] after [cancel] or [timeout], a [CloudError] if
  /// the server refuses. A request that fails on the way (the app was in
  /// the background while the browser was up, the network changed, the
  /// server is busy) is made again.
  Future<NextcloudLogin> poll(Uri endpoint, String token) async {
    final until = DateTime.now().add(timeout);
    while (true) {
      if (_cancelled || DateTime.now().isAfter(until)) {
        throw const NextcloudCancelled();
      }
      http.Response? r;
      try {
        r = await _post(endpoint, {'token': token});
      } on CloudError catch (e) {
        if (e.problem != CloudProblem.unreachable) rethrow;
      }
      if (_cancelled) throw const NextcloudCancelled();
      if (r != null) {
        final status = r.statusCode;
        if (status == 200) return _finish(r.body);
        // 404 until the user grants access.
        if (status != 404 && status != 429 && status < 500) {
          throw CloudError(CloudProblem.status, status: status);
        }
      }
      await Future<void>.delayed(interval);
    }
  }

  /// Reads the granted login, then the user's id (their WebDAV folder is
  /// named by it, which can differ from the login name) and display name.
  Future<NextcloudLogin> _finish(String body) async {
    final j = (jsonDecode(body) as Map).cast<String, Object?>();
    final server = Uri.parse(j['server'] as String? ?? '');
    final login = j['loginName'] as String? ?? '';
    final password = j['appPassword'] as String? ?? '';
    final base = server.path.endsWith('/')
        ? server
        : server.replace(path: '${server.path}/');
    var id = login;
    var display = '';
    try {
      final r = await _send(
        http.Request('GET', base.resolve('ocs/v1.php/cloud/user?format=json'))
          ..headers.addAll({
            'OCS-APIRequest': 'true',
            'Accept': 'application/json',
            'Authorization':
                'Basic ${base64.encode(utf8.encode('$login:$password'))}',
          }),
      );
      if (r.statusCode == 200) {
        final ocs = ((jsonDecode(r.body) as Map)['ocs'] as Map?) ?? const {};
        final data = (ocs['data'] as Map?) ?? const {};
        id = (data['id'] as String?) ?? login;
        display = (data['display-name'] as String?) ?? '';
      }
    } on Object {
      // The login name works as the id on most servers.
    }
    final dav = base.resolve(
      'remote.php/dav/files/${Uri.encodeComponent(id)}/',
    );
    return NextcloudLogin(
      dav: dav,
      loginName: login,
      appPassword: password,
      name: display.isEmpty
          ? '$login@${server.host}'
          : '$display (${server.host})',
    );
  }

  Future<http.Response> _post(Uri uri, Map<String, String> fields) => _send(
    http.Request('POST', uri)
      ..headers['Accept'] = 'application/json'
      ..bodyFields = fields,
  );

  Future<http.Response> _send(http.Request request) async {
    request.headers['User-Agent'] = userAgent;
    final c = client ?? http.Client();
    try {
      final streamed = await c
          .send(request)
          .timeout(const Duration(seconds: 30));
      return await http.Response.fromStream(streamed);
    } on SocketException {
      throw const CloudError(CloudProblem.unreachable);
    } on HandshakeException {
      throw const CloudError(CloudProblem.unreachable);
    } on TimeoutException {
      throw const CloudError(CloudProblem.unreachable);
    } on http.ClientException {
      throw const CloudError(CloudProblem.unreachable);
    } finally {
      if (client == null) c.close();
    }
  }
}

/// The sign-in was cancelled, or the browser page expired.
class NextcloudCancelled implements Exception {
  const NextcloudCancelled();
}
