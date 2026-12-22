import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/known_problem.dart';
import '../../../../core/net/moving_send.dart';
import '../oauth/oauth.dart';

/// Microsoft Graph couldn't be reached, after retrying.
class GraphOffline implements KnownProblem {
  const GraphOffline();

  @override
  String toString() => 'GraphOffline';
}

/// Requests to Microsoft Graph for one OneDrive account: adds the access
/// token, renews it once when Graph answers 401, and retries network
/// failures, 5xx and throttling (429/503, honouring `Retry-After`).
/// Answers are returned as they are; mapping them to errors is the
/// caller's job. Throws [GraphOffline] when the service can't be reached
/// and [OAuthFailed] when the account must sign in again.
class GraphClient {
  GraphClient({
    required this.tokens,
    http.Client? client,
    Future<void> Function(Duration)? sleep,
    this.attempts = 4,
  }) : client = client ?? http.Client(),
       _sleep = sleep ?? Future<void>.delayed;

  final OAuthTokenStore tokens;
  final http.Client client;
  final Future<void> Function(Duration) _sleep;

  /// How many times a request is tried.
  final int attempts;

  static const base = 'https://graph.microsoft.com/v1.0';
  static const _timeout = Duration(minutes: 5);

  /// The Graph address of the item at [path] in the user's drive ("" or
  /// "/" : the root), with [suffix] ("/children", "/content"…) and
  /// [query] added.
  static Uri item(
    String path, {
    String suffix = '',
    Map<String, String>? query,
  }) {
    final segs = path.split('/').where((s) => s.isNotEmpty);
    final at = segs.isEmpty
        ? '/me/drive/root'
        : '/me/drive/root:/${segs.map(Uri.encodeComponent).join('/')}'
              '${suffix.isEmpty ? '' : ':'}';
    final uri = Uri.parse('$base$at$suffix');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  /// Sends a request built fresh for each attempt by [build]. [auth]
  /// false: no access token (upload sessions and download links carry
  /// their own).
  Future<http.StreamedResponse> send(
    http.BaseRequest Function() build, {
    bool auth = true,
  }) async {
    var refreshed = false;
    for (var attempt = 1; ; attempt++) {
      http.StreamedResponse resp;
      try {
        final r = build();
        if (auth) {
          final token = await tokens.accessToken(forceRefresh: refreshed);
          r.headers['Authorization'] = 'Bearer $token';
        }
        resp = await sendWhileMoving(client, r, _timeout);
      } on SocketException {
        if (attempt >= attempts) throw const GraphOffline();
        await _sleep(_backoff(attempt));
        continue;
      } on TimeoutException {
        if (attempt >= attempts) throw const GraphOffline();
        await _sleep(_backoff(attempt));
        continue;
      } on http.ClientException {
        if (attempt >= attempts) throw const GraphOffline();
        await _sleep(_backoff(attempt));
        continue;
      } on HandshakeException {
        throw const GraphOffline();
      }
      final s = resp.statusCode;
      if (s == 401 && auth && !refreshed) {
        await resp.stream.drain<void>();
        refreshed = true;
        attempt--;
        continue;
      }
      final retry = s == 429 || (s >= 500 && s != 507 && s != 501);
      if (retry && attempt < attempts) {
        await resp.stream.drain<void>();
        await _sleep(_retryAfter(resp.headers) ?? _backoff(attempt));
        continue;
      }
      return resp;
    }
  }

  /// [send], read whole.
  Future<http.Response> call(
    http.BaseRequest Function() build, {
    bool auth = true,
  }) async {
    final r = await send(build, auth: auth);
    try {
      return await readWhileMoving(r, _timeout);
    } on TimeoutException {
      throw const GraphOffline();
    } on http.ClientException {
      throw const GraphOffline();
    } on SocketException {
      throw const GraphOffline();
    }
  }

  /// A request with an optional JSON [json] or raw [bytes] body.
  static http.Request request(
    String method,
    Uri uri, {
    Object? json,
    List<int>? bytes,
    Map<String, String> headers = const {},
  }) {
    final r = http.Request(method, uri)..headers.addAll(headers);
    if (json != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(json);
    } else if (bytes != null) {
      r.bodyBytes = bytes;
    }
    return r;
  }

  /// GETs [uri] as JSON (auth'd), or the raw response when it failed.
  Future<(Map<String, Object?>?, http.Response)> getJson(Uri uri) async {
    final r = await call(() => request('GET', uri));
    if (r.statusCode >= 300) return (null, r);
    return (decode(r), r);
  }

  /// Every item of a Graph collection starting at [uri], following
  /// `@odata.nextLink`. Null with the failed response if a page failed.
  Future<(List<Map<String, Object?>>?, http.Response?)> collect(Uri uri) async {
    final out = <Map<String, Object?>>[];
    Uri? next = uri;
    while (next != null) {
      final (j, r) = await getJson(next);
      if (j == null) return (null, r);
      for (final v in (j['value'] as List?) ?? const []) {
        if (v is Map) out.add(v.cast());
      }
      final link = j['@odata.nextLink'] as String?;
      next = link == null ? null : Uri.parse(link);
    }
    return (out, null);
  }

  /// A JSON object answer, or an empty map when it isn't one.
  static Map<String, Object?> decode(http.Response r) {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map ? j.cast() : const {};
    } on FormatException {
      return const {};
    }
  }

  /// The `error.code` of a Graph error answer ('' if none).
  static String errorCode(http.Response r) {
    final e = decode(r)['error'];
    return e is Map ? (e['code'] as String? ?? '') : '';
  }

  static Duration _backoff(int attempt) => Duration(seconds: 1 << attempt);

  static Duration? _retryAfter(Map<String, String> headers) {
    final secs = int.tryParse(headers['retry-after'] ?? '');
    if (secs == null) return null;
    return Duration(seconds: secs.clamp(0, 120));
  }
}
