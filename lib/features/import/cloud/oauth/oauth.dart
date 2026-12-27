import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/app_work.dart';
import '../../../../core/known_problem.dart';
import '../cloud_accounts.dart';
import '../cloud_service.dart';

/// How to sign in to one cloud service with OAuth 2 (authorization code
/// with PKCE, no client secret kept in the app).
class OAuthConfig {
  const OAuthConfig({
    required this.authorize,
    required this.token,
    required this.clientId,
    required this.scopes,
    required this.mobileRedirect,
    this.extra = const {},
    this.desktopClientId,
    this.desktopSecret = '',
  });

  final Uri authorize;
  final Uri token;

  /// The app's id at the service ('' : not set up, so the service can't
  /// be connected in this build).
  final String clientId;

  /// A separate id for desktop sign-in, where the service needs one.
  final String? desktopClientId;

  /// A desktop client's published secret, where the service gives one to
  /// installed apps (not a real secret).
  final String desktopSecret;
  final List<String> scopes;

  /// Where the service sends mobile sign-ins back (a link the app opens).
  final Uri mobileRedirect;

  /// Extra parameters for the sign-in page.
  final Map<String, String> extra;

  /// Whether this platform's client id was built in (desktop needs its
  /// own where the service has one: Google's mobile id can't sign in there).
  bool get configured => _clientId.isNotEmpty;

  static bool get _desktop =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  String get _clientId => _desktop ? (desktopClientId ?? clientId) : clientId;

  /// This config asking for [scopes] instead, with [extra] added to the
  /// sign-in page's parameters.
  OAuthConfig copyWith({
    List<String>? scopes,
    Map<String, String> extra = const {},
  }) => OAuthConfig(
    authorize: authorize,
    token: token,
    clientId: clientId,
    scopes: scopes ?? this.scopes,
    mobileRedirect: mobileRedirect,
    extra: {...this.extra, ...extra},
    desktopClientId: desktopClientId,
    desktopSecret: desktopSecret,
  );
}

/// Tokens from a sign-in.
class OAuthTokens {
  const OAuthTokens({
    required this.access,
    required this.refresh,
    required this.expires,
    this.clientId = '',
  });

  factory OAuthTokens.fromJson(Map<String, Object?> j) => OAuthTokens(
    access: j['a'] as String? ?? '',
    refresh: j['r'] as String? ?? '',
    expires: DateTime.tryParse(j['e'] as String? ?? '') ?? DateTime.utc(1970),
    clientId: j['c'] as String? ?? '',
  );

  final String access;
  final String refresh;
  final DateTime expires;

  /// The client id the tokens were issued to (refreshing needs it).
  final String clientId;

  bool get expired => DateTime.now().toUtc().isAfter(
    expires.subtract(const Duration(minutes: 2)),
  );

  Map<String, Object?> toJson() => {
    'a': access,
    'r': refresh,
    'e': expires.toUtc().toIso8601String(),
    'c': clientId,
  };
}

/// Signing in was cancelled, or the service refused.
class OAuthFailed implements KnownProblem {
  const OAuthFailed(this.reason);

  final String reason;

  @override
  String toString() => 'OAuthFailed: $reason';
}

/// Signs in to a service in the browser: desktop catches the answer on a
/// local address (loopback), mobile through the app's `encore://oauth/…`
/// link. Returns the tokens.
Future<OAuthTokens> oauthSignIn(
  OAuthConfig c, {
  Duration timeout = const Duration(minutes: 5),
}) async => (await oauthAuthorize(c, timeout: timeout)).tokens;

/// [oauthSignIn], also returning every parameter the service sent back
/// with its answer (Google's picker adds the picked files' ids).
Future<({OAuthTokens tokens, Map<String, String> answer})> oauthAuthorize(
  OAuthConfig c, {
  Duration timeout = const Duration(minutes: 5),
}) async {
  if (!c.configured) throw const OAuthFailed('not configured');
  final verifier = _random(64);
  final challenge = base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');
  final state = _random(24);
  HttpServer? server;
  final Uri redirect;
  final Future<Uri> answer;
  if (OAuthConfig._desktop) {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    redirect = Uri.parse('http://127.0.0.1:${server.port}/callback');
    answer = server.first.then((req) async {
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.html
        ..write(
          '<html><body style="font-family:sans-serif">'
          'Encore Sheets is signed in. You can close this window.'
          '</body></html>',
        );
      await req.response.close();
      return req.uri;
    });
  } else {
    redirect = c.mobileRedirect;
    answer = AppLinks().uriLinkStream.firstWhere(
      (u) =>
          u.scheme == redirect.scheme &&
          (u.host == redirect.host || redirect.host.isEmpty) &&
          u.path == redirect.path,
    );
  }
  try {
    final url = c.authorize.replace(
      queryParameters: {
        ...c.authorize.queryParameters,
        'client_id': c._clientId,
        'response_type': 'code',
        'redirect_uri': redirect.toString(),
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'state': state,
        if (c.scopes.isNotEmpty) 'scope': c.scopes.join(' '),
        ...c.extra,
      },
    );
    final back = await AppWork.during(() async {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw const OAuthFailed('no browser');
      }
      return answer.timeout(timeout);
    });
    if (back.queryParameters['state'] != state) {
      throw const OAuthFailed('state');
    }
    final code = back.queryParameters['code'];
    if (code == null) {
      throw OAuthFailed(back.queryParameters['error'] ?? 'no code');
    }
    final tokens = await _exchange(c, {
      'grant_type': 'authorization_code',
      'code': code,
      'redirect_uri': redirect.toString(),
      'code_verifier': verifier,
    }, previousRefresh: '');
    return (tokens: tokens, answer: back.queryParameters);
  } on TimeoutException {
    throw const OAuthFailed('timeout');
  } finally {
    await server?.close(force: true);
  }
}

Future<OAuthTokens> _exchange(
  OAuthConfig c,
  Map<String, String> fields, {
  required String previousRefresh,
  http.Client? client,
}) async {
  final id = c._clientId;
  final body = {
    ...fields,
    'client_id': id,
    if (OAuthConfig._desktop && c.desktopSecret.isNotEmpty)
      'client_secret': c.desktopSecret,
  };
  final r = await (client ?? http.Client())
      .post(c.token, body: body)
      .timeout(const Duration(seconds: 60));
  final s = r.statusCode;
  if (s >= 500 || s == 429 || s == 408) {
    // The service's trouble, not the sign-in's: callers try again, as when
    // it can't be reached.
    throw http.ClientException('token $s', c.token);
  }
  if (s >= 300) {
    throw OAuthFailed('token ${r.statusCode}');
  }
  final j = (jsonDecode(r.body) as Map).cast<String, Object?>();
  final secs = (j['expires_in'] as num?)?.toInt() ?? 3600;
  return OAuthTokens(
    access: j['access_token'] as String? ?? '',
    refresh: j['refresh_token'] as String? ?? previousRefresh,
    expires: DateTime.now().toUtc().add(Duration(seconds: secs)),
    clientId: id,
  );
}

String _random(int n) {
  const chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
  final r = Random.secure();
  return [for (var i = 0; i < n; i++) chars[r.nextInt(chars.length)]].join();
}

/// An account's tokens, kept in secure storage as the account's secret,
/// refreshed when they expire.
class OAuthTokenStore {
  OAuthTokenStore(
    this.accounts,
    this.account, {
    OAuthConfig? config,
    this.client,
  }) : config = config ?? oauthConfigFor(account.service);

  final CloudAccounts accounts;
  final CloudAccount account;
  final OAuthConfig config;
  final http.Client? client;

  OAuthTokens? _tokens;

  /// A valid access token, refreshed if needed. Throws [OAuthFailed] when
  /// the account must sign in again, and a network error (such as
  /// [http.ClientException]) when the service can't answer now.
  Future<String> accessToken({bool forceRefresh = false}) async {
    var t = _tokens;
    if (t == null) {
      final raw = await accounts.secret(account);
      if (raw.isEmpty) throw const OAuthFailed('signed out');
      t = OAuthTokens.fromJson((jsonDecode(raw) as Map).cast());
    }
    if (forceRefresh || t.expired) {
      if (t.refresh.isEmpty) throw const OAuthFailed('expired');
      t = await _exchange(
        config,
        {'grant_type': 'refresh_token', 'refresh_token': t.refresh},
        previousRefresh: t.refresh,
        client: client,
      );
      // Disconnected meanwhile: nothing of it is kept.
      if (accounts.byId(account.id) != null) {
        await accounts.setSecret(account, jsonEncode(t.toJson()));
      }
    }
    _tokens = t;
    return t.access;
  }
}

/// Client ids come from the build (`--dart-define`), so none are kept in
/// the source: ENCORE_DROPBOX_KEY, ENCORE_ONEDRIVE_ID, ENCORE_GOOGLE_ID
/// (mobile), ENCORE_GOOGLE_DESKTOP_ID and ENCORE_GOOGLE_DESKTOP_SECRET.
OAuthConfig oauthConfigFor(CloudService s) => switch (s) {
  CloudService.dropbox => OAuthConfig(
    authorize: Uri.parse('https://www.dropbox.com/oauth2/authorize'),
    token: Uri.parse('https://api.dropboxapi.com/oauth2/token'),
    clientId: const String.fromEnvironment('ENCORE_DROPBOX_KEY'),
    scopes: const [
      'files.metadata.read',
      'files.content.read',
      'files.content.write',
      'account_info.read',
    ],
    mobileRedirect: Uri.parse('encore://oauth/dropbox'),
    extra: const {'token_access_type': 'offline'},
  ),
  CloudService.oneDrive => OAuthConfig(
    authorize: Uri.parse(
      'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
    ),
    token: Uri.parse(
      'https://login.microsoftonline.com/common/oauth2/v2.0/token',
    ),
    clientId: const String.fromEnvironment('ENCORE_ONEDRIVE_ID'),
    scopes: const ['Files.ReadWrite', 'User.Read', 'offline_access'],
    mobileRedirect: Uri.parse('encore://oauth/onedrive'),
  ),
  CloudService.googleDrive => OAuthConfig(
    authorize: Uri.parse('https://accounts.google.com/o/oauth2/v2/auth'),
    token: Uri.parse('https://oauth2.googleapis.com/token'),
    clientId: const String.fromEnvironment('ENCORE_GOOGLE_ID'),
    desktopClientId: const String.fromEnvironment('ENCORE_GOOGLE_DESKTOP_ID'),
    desktopSecret: const String.fromEnvironment('ENCORE_GOOGLE_DESKTOP_SECRET'),
    scopes: const [
      'https://www.googleapis.com/auth/drive.file',
      'openid',
      'email',
    ],
    mobileRedirect: Uri.parse(
      '${_reverse(const String.fromEnvironment('ENCORE_GOOGLE_ID'))}:/oauth2redirect',
    ),
    extra: const {'access_type': 'offline', 'prompt': 'consent'},
  ),
  _ => throw UnsupportedError('${s.name} has no OAuth sign-in'),
};

/// Google's mobile redirect scheme: the client id reversed
/// ("com.googleusercontent.apps.123-abc").
String _reverse(String clientId) =>
    clientId.isEmpty ? 'encore' : clientId.split('.').reversed.join('.');
