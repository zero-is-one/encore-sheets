import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../../core/known_problem.dart';
import '../../../../core/net/moving_send.dart';
import '../oauth/oauth.dart';

/// Gives an access token; [forceRefresh] renews it first. Throws
/// [OAuthFailed] when the account must sign in again.
typedef DropboxToken = Future<String> Function({bool forceRefresh});

/// Why a Dropbox request failed.
class DropboxFailure implements KnownProblem {
  const DropboxFailure({this.status, this.summary = '', this.auth = false});

  /// The HTTP status (null: the service couldn't be reached).
  final int? status;

  /// Dropbox's `error_summary` ("path/not_found/..") for a 409.
  final String summary;

  /// Not signed in, or the sign-in couldn't be renewed.
  final bool auth;

  bool get unreachable => status == null && !auth;
  bool get notFound => summary.contains('not_found');
  bool get conflict => summary.contains('conflict');
  bool get full => summary.contains('insufficient_space');

  @override
  String toString() =>
      'DropboxFailure: ${auth ? 'auth' : status ?? 'unreachable'} $summary';
}

/// A request body: bytes, or a slice of a file streamed from disk (read
/// afresh on each attempt).
class DropboxBody {
  const DropboxBody.bytes(List<int> this.bytes)
    : file = null,
      start = 0,
      end = 0;

  const DropboxBody.file(File this.file, this.start, this.end) : bytes = null;

  final List<int>? bytes;
  final File? file;
  final int start;
  final int end;
}

/// Dropbox's HTTP API v2: RPC calls (JSON in, JSON out) on
/// api.dropboxapi.com and content calls (arguments in the
/// `Dropbox-API-Arg` header) on content.dropboxapi.com. Retries network
/// errors, 5xx and 429 a few times, and renews the token once on 401.
class DropboxApi {
  DropboxApi({
    required this.token,
    http.Client? client,
    this.retryDelay = const Duration(seconds: 1),
    this.quiet = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  /// The API for [tokens].
  factory DropboxApi.of(
    OAuthTokenStore tokens, {
    http.Client? client,
    Duration retryDelay = const Duration(seconds: 1),
  }) => DropboxApi(
    token: ({bool forceRefresh = false}) =>
        tokens.accessToken(forceRefresh: forceRefresh),
    client: client,
    retryDelay: retryDelay,
  );

  static final _rpcBase = Uri.parse('https://api.dropboxapi.com/2/');
  static final _contentBase = Uri.parse('https://content.dropboxapi.com/2/');

  final DropboxToken token;
  final http.Client _client;

  /// The first wait between retries (doubled each time).
  final Duration retryDelay;

  /// How long an answer may stand still before it's given up.
  final Duration quiet;

  static const _attempts = 3;

  /// Calls RPC [endpoint] ("files/list_folder") with [args] (null: none).
  Future<Map<String, Object?>> rpc(String endpoint, Object? args) async {
    final r = await _send(
      _rpcBase.resolve(endpoint),
      headers: {'Content-Type': 'application/json'},
      body: DropboxBody.bytes(utf8.encode(jsonEncode(args))),
    );
    final text = utf8.decode(await read(r));
    if (text.isEmpty || text == 'null') return const {};
    final j = jsonDecode(text);
    return j is Map ? j.cast<String, Object?>() : const {};
  }

  /// Calls content [endpoint] ("files/download") with [arg]; the answer's
  /// body is the caller's to [read] or drain. Its metadata is in
  /// [resultOf].
  Future<http.StreamedResponse> content(
    String endpoint,
    Object? arg, {
    DropboxBody? body,
  }) => _send(
    _contentBase.resolve(endpoint),
    headers: {
      'Dropbox-API-Arg': headerJson(arg),
      if (body != null) 'Content-Type': 'application/octet-stream',
    },
    body: body,
  );

  /// [r]'s body, whole. Throws a [DropboxFailure] when the connection is
  /// lost, or nothing arrives for [quiet].
  Future<Uint8List> read(http.StreamedResponse r) async {
    try {
      return (await readWhileMoving(r, quiet)).bodyBytes;
    } on SocketException {
      throw const DropboxFailure();
    } on TimeoutException {
      throw const DropboxFailure();
    } on http.ClientException {
      throw const DropboxFailure();
    } on HttpException {
      throw const DropboxFailure();
    }
  }

  /// The metadata a content call answered with (`Dropbox-API-Result`).
  static Map<String, Object?> resultOf(http.BaseResponse r) {
    final raw = r.headers['dropbox-api-result'];
    if (raw == null || raw.isEmpty) return const {};
    final j = jsonDecode(raw);
    return j is Map ? j.cast<String, Object?>() : const {};
  }

  /// [value] as JSON safe in an HTTP header: everything past ASCII (and
  /// DEL) escaped as `\uXXXX`.
  static String headerJson(Object? value) {
    final s = jsonEncode(value);
    final out = StringBuffer();
    for (final c in s.codeUnits) {
      if (c > 0x7e) {
        out.write('\\u${c.toRadixString(16).padLeft(4, '0')}');
      } else {
        out.writeCharCode(c);
      }
    }
    return out.toString();
  }

  Future<http.StreamedResponse> _send(
    Uri uri, {
    required Map<String, String> headers,
    DropboxBody? body,
  }) async {
    var refreshed = false;
    var force = false;
    for (var attempt = 0; ; attempt++) {
      final last = attempt >= _attempts - 1;
      var wait = retryDelay * (1 << attempt);
      try {
        final String access;
        try {
          access = await token(forceRefresh: force);
          force = false;
        } on OAuthFailed {
          throw const DropboxFailure(auth: true);
        }
        final req = _request(uri, body)
          ..headers.addAll({...headers, 'Authorization': 'Bearer $access'});
        final r = await sendWhileMoving(
          _client,
          req,
          const Duration(minutes: 5),
        );
        final s = r.statusCode;
        if (s < 300) return r;
        final text = utf8.decode(
          (await readWhileMoving(r, quiet)).bodyBytes,
          allowMalformed: true,
        );
        if (s == 401) {
          if (!refreshed) {
            // Renew the token once and ask again (not counted as a retry).
            refreshed = force = true;
            attempt--;
            continue;
          }
          throw DropboxFailure(status: s, auth: true);
        }
        if ((s >= 500 || s == 429) && !last) {
          final after = int.tryParse(r.headers['retry-after'] ?? '');
          if (after != null) wait = Duration(seconds: after.clamp(0, 60));
          await Future<void>.delayed(wait);
          continue;
        }
        throw DropboxFailure(status: s, summary: _summary(text));
      } on SocketException {
        if (last) throw const DropboxFailure();
      } on TimeoutException {
        if (last) throw const DropboxFailure();
      } on http.ClientException {
        if (last) throw const DropboxFailure();
      } on HandshakeException {
        throw const DropboxFailure();
      }
      await Future<void>.delayed(wait);
    }
  }

  static http.BaseRequest _request(Uri uri, DropboxBody? body) {
    final file = body?.file;
    if (file != null) {
      final r = http.StreamedRequest('POST', uri)
        ..contentLength = body!.end - body.start;
      unawaited(file.openRead(body.start, body.end).pipe(r.sink));
      return r;
    }
    final r = http.Request('POST', uri);
    final bytes = body?.bytes;
    if (bytes != null) r.bodyBytes = bytes;
    return r;
  }

  static String _summary(String text) {
    try {
      final j = jsonDecode(text);
      if (j is Map) return '${j['error_summary'] ?? ''}';
    } on FormatException {
      // Not JSON: a plain-text error.
    }
    return text.length > 200 ? text.substring(0, 200) : text;
  }
}
