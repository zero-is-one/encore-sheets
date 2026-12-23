import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'ai_models.dart';
import 'ai_store.dart';
import 'mcp_http.dart';
import 'mcp_pages.dart';

typedef _Grant = ({
  String redirectUri,
  String challenge,
  String name,
  DateTime expires,
});

/// Pairing: an assistant trades the one-time connection code for a
/// long-lived token.
///
/// Two ways in:
/// - OAuth 2.1 with PKCE, as MCP clients (and `mcp-remote`) do it: the
///   client registers, opens `/authorize` in a browser, the user types the
///   connection code there, and `/token` hands back the token.
/// - `POST /pair` with `{"code": "...", "name": "..."}` for scripts.
class McpOAuth {
  /// Registered clients' names and redirect addresses (in memory: clients
  /// register again after the app restarts).
  final Map<String, ({String? name, List<String> redirects})> _clients = {};
  final Map<String, _Grant> _grants = {};

  /// Handles [req] if it's a pairing address; false if it isn't one.
  Future<bool> handle(HttpRequest req, String base) async {
    final path = req.uri.path;
    final get = req.method == 'GET';
    if (get && path.startsWith('/.well-known/oauth-protected-resource')) {
      await sendJson(req, 200, {
        'resource': '$base/mcp',
        'authorization_servers': [base],
        'bearer_methods_supported': ['header'],
      });
    } else if (get && path.startsWith('/.well-known/oauth-authorization')) {
      await sendJson(req, 200, _metadata(base));
    } else if (get && path.startsWith('/.well-known/openid-configuration')) {
      await sendJson(req, 200, _metadata(base));
    } else if (req.method == 'POST' && path == '/register') {
      await _register(req);
    } else if (path == '/authorize' && (get || req.method == 'POST')) {
      await _authorize(req);
    } else if (req.method == 'POST' && path == '/token') {
      await _token(req);
    } else if (req.method == 'POST' && path == '/pair') {
      await _pair(req);
    } else {
      return false;
    }
    return true;
  }

  Map<String, Object?> _metadata(String base) => {
    'issuer': base,
    'authorization_endpoint': '$base/authorize',
    'token_endpoint': '$base/token',
    'registration_endpoint': '$base/register',
    'response_types_supported': ['code'],
    'grant_types_supported': ['authorization_code'],
    'code_challenge_methods_supported': ['S256'],
    'token_endpoint_auth_methods_supported': ['none'],
  };

  Future<void> _register(HttpRequest req) async {
    final body = await readJson(req);
    final redirects = [
      for (final r in (body?['redirect_uris'] as List?) ?? const [])
        if (r is String) r,
    ];
    if (body == null || redirects.isEmpty) {
      return sendJson(req, 400, {'error': 'invalid_client_metadata'});
    }
    final id = randomToken(16);
    final given = body['client_name'] as String?;
    final name = given ?? 'Assistant';
    _clients[id] = (name: given, redirects: redirects);
    await sendJson(req, 201, {
      'client_id': id,
      'client_name': name,
      'redirect_uris': redirects,
      'grant_types': ['authorization_code'],
      'response_types': ['code'],
      'token_endpoint_auth_method': 'none',
    });
  }

  /// Redirects back to the client are allowed to this computer, or to an
  /// address the client registered.
  bool _redirectOk(String? clientId, String uri) {
    final u = Uri.tryParse(uri);
    if (u == null || !u.hasScheme) return false;
    if (_clients[clientId]?.redirects.contains(uri) ?? false) return true;
    return u.scheme == 'http' &&
        (u.host == 'localhost' || u.host == '127.0.0.1' || u.host == '[::1]');
  }

  Future<void> _authorize(HttpRequest req) async {
    final q = req.method == 'POST'
        ? Uri.splitQueryString(await readBody(req) ?? '')
        : req.uri.queryParameters;
    final redirect = q['redirect_uri'] ?? '';
    final challenge = q['code_challenge'] ?? '';
    if (!_redirectOk(q['client_id'], redirect) ||
        challenge.isEmpty ||
        q['code_challenge_method'] != 'S256' ||
        q['response_type'] != 'code') {
      return sendHtml(req, 400, errorPage('This connection link is invalid.'));
    }
    final client = _clients[q['client_id']]?.name;
    if (req.method == 'GET') {
      return sendHtml(req, 200, codePage(q, client: client));
    }
    final store = AiStore.shared;
    if (!store.redeemCode(q['code'] ?? '')) {
      return sendHtml(
        req,
        200,
        codePage(
          q,
          client: client,
          error: store.codeValid
              ? "That code doesn't match. Check it in Encore Sheets."
              : 'No connection code is active. Generate one in Encore '
                    'Sheets › Tools › Connect an AI.',
        ),
      );
    }
    final grant = randomToken(24);
    _grants[grant] = (
      redirectUri: redirect,
      challenge: challenge,
      name: client ?? 'Assistant',
      expires: DateTime.now().add(const Duration(minutes: 5)),
    );
    final back = Uri.parse(redirect);
    final to = back.replace(
      queryParameters: {
        ...back.queryParameters,
        'code': grant,
        'state': ?q['state'],
      },
    );
    req.response
      ..statusCode = HttpStatus.found
      ..headers.set(HttpHeaders.locationHeader, to.toString());
    await req.response.close();
  }

  Future<void> _token(HttpRequest req) async {
    final f = Uri.splitQueryString(await readBody(req) ?? '');
    final g = _grants.remove(f['code']);
    final verifier = f['code_verifier'] ?? '';
    final hashed = base64Url
        .encode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
    if (f['grant_type'] != 'authorization_code' ||
        g == null ||
        DateTime.now().isAfter(g.expires) ||
        g.redirectUri != f['redirect_uri'] ||
        hashed != g.challenge) {
      return sendJson(req, 400, {'error': 'invalid_grant'});
    }
    final a = AiStore.shared.addAssistant(g.name);
    await sendJson(req, 200, {'access_token': a.token, 'token_type': 'Bearer'});
  }

  Future<void> _pair(HttpRequest req) async {
    final body = await readJson(req);
    final code = body?['code'];
    if (code is! String || !AiStore.shared.redeemCode(code)) {
      return sendJson(req, 401, {'error': 'Invalid or expired code'});
    }
    final a = AiStore.shared.addAssistant(body!['name'] as String? ?? '');
    await sendJson(req, 200, {'token': a.token, 'name': a.name});
  }
}
