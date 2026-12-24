import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/net/moving_send.dart';
import '../../import/cloud/oauth/oauth.dart';
import 'sync_drive.dart';

/// Google Drive API v3 requests for sync: a fresh token on each, tried
/// again after network errors, 5xx and rate limits, and after one forced
/// token refresh on 401. Failures are [DriveError]s.
class GoogleDriveApi {
  GoogleDriveApi({
    required this.tokens,
    http.Client? client,
    this.retryDelay = const Duration(seconds: 1),
    this.chunkSize = 8 << 20,
  }) : _http = client ?? http.Client();

  final OAuthTokenStore tokens;
  final http.Client _http;

  /// The first wait before a failed request is tried again (doubling).
  final Duration retryDelay;

  /// The size of each piece of a resumable upload (a multiple of 256 KiB).
  final int chunkSize;

  static const api = 'https://www.googleapis.com/drive/v3';
  static const uploadApi = 'https://www.googleapis.com/upload/drive/v3';
  static const folderMime = 'application/vnd.google-apps.folder';

  /// The fields read for every file.
  static const fields =
      'id,name,mimeType,size,modifiedTime,headRevisionId,version';
  static const _tries = 4;

  static Uri uri(String path, [Map<String, String> query = const {}]) =>
      Uri.parse(path).replace(queryParameters: query.isEmpty ? null : query);

  /// A file's rev: its head revision (changes with its content).
  static String rev(Map<String, Object?> j) =>
      j['headRevisionId'] as String? ?? '${j['version'] ?? ''}';

  static bool isFolder(Map<String, Object?> j) => j['mimeType'] == folderMime;

  /// [s] quoted for a files.list query.
  static String esc(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

  /// Sends a request. An error answer comes back with its body read.
  Future<http.StreamedResponse> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int>? body,
    int tries = _tries,
  }) async {
    var refreshed = false;
    var force = false;
    for (var attempt = 0; ; attempt++) {
      final http.StreamedResponse resp;
      try {
        final token = await tokens.accessToken(forceRefresh: force);
        force = false;
        final r = http.Request(method, uri)
          ..headers.addAll({'Authorization': 'Bearer $token', ...headers});
        if (body != null) r.bodyBytes = body;
        resp = offlineWhenLost(
          whileArriving(
            await sendWhileMoving(_http, r, const Duration(minutes: 5)),
            _quiet,
          ),
        );
      } on OAuthFailed catch (e) {
        throw DriveError(DriveProblem.auth, detail: e.reason);
      } on Object catch (e) {
        if (!_network(e)) rethrow;
        if (attempt >= tries - 1) {
          throw DriveError(DriveProblem.unreachable, detail: '$e');
        }
        await wait(attempt);
        continue;
      }
      final s = resp.statusCode;
      if (s < 400) return resp;
      final bytes = await resp.stream.toBytes();
      if (s == 401 && !refreshed) {
        refreshed = force = true;
        attempt--;
        continue;
      }
      final retry =
          s >= 500 ||
          s == 429 ||
          (s == 403 && _rateLimited.contains(_reason(bytes)));
      if (retry && attempt < tries - 1) {
        await wait(attempt);
        continue;
      }
      return http.StreamedResponse(
        Stream.value(bytes),
        s,
        headers: resp.headers,
      );
    }
  }

  /// How long an answer may stand still before it is given up.
  static const _quiet = Duration(minutes: 1);

  static bool _network(Object e) =>
      e is IOException || e is TimeoutException || e is http.ClientException;

  Future<void> wait(int attempt) =>
      Future<void>.delayed(retryDelay * (1 << attempt));

  static const _rateLimited = {'rateLimitExceeded', 'userRateLimitExceeded'};

  /// The `reason` of a Drive error answer.
  static String _reason(List<int> body) {
    try {
      final e = (jsonDecode(utf8.decode(body)) as Map)['error'] as Map;
      final errors = e['errors'] as List?;
      return (errors?.firstOrNull as Map?)?['reason'] as String? ??
          e['status'] as String? ??
          '';
    } on Object {
      return '';
    }
  }

  /// Throws the [DriveError] for an error answer.
  static Future<Never> fail(http.StreamedResponse r) async {
    final reason = _reason(await r.stream.toBytes());
    final s = r.statusCode;
    if (s == 401) throw DriveError(DriveProblem.auth, status: s);
    if (reason == 'storageQuotaExceeded') {
      throw DriveError(DriveProblem.full, status: s, detail: reason);
    }
    throw DriveError(DriveProblem.status, status: s, detail: reason);
  }

  static Future<Map<String, Object?>> _body(http.StreamedResponse r) async {
    final text = await r.stream.bytesToString();
    if (text.trim().isEmpty) return const {};
    return (jsonDecode(text) as Map).cast<String, Object?>();
  }

  /// A JSON request; null on 404 when [allow404].
  Future<Map<String, Object?>?> json(
    String method,
    Uri uri, {
    Object? body,
    bool allow404 = false,
  }) async {
    final r = await send(
      method,
      uri,
      body: body == null ? null : utf8.encode(jsonEncode(body)),
      headers: body == null
          ? const {}
          : const {'Content-Type': 'application/json; charset=UTF-8'},
    );
    if (r.statusCode == 404 && allow404) {
      await r.stream.drain<void>();
      return null;
    }
    if (r.statusCode >= 300) await fail(r);
    return _body(r);
  }

  /// What's in folder [parent] (named [name], only folders or only files
  /// when [folders] is set), oldest first.
  Future<List<Map<String, Object?>>> children(
    String parent, {
    String? name,
    bool? folders,
  }) async {
    final q = StringBuffer("'${esc(parent)}' in parents and trashed=false");
    if (name != null) q.write(" and name='${esc(name)}'");
    if (folders != null) {
      q.write(" and mimeType ${folders ? '=' : '!='} '$folderMime'");
    }
    final out = <Map<String, Object?>>[];
    String? page;
    do {
      final j = (await json(
        'GET',
        uri('$api/files', {
          'q': q.toString(),
          'fields': 'nextPageToken,files($fields)',
          'pageSize': '1000',
          'orderBy': 'createdTime',
          'spaces': 'drive',
          'pageToken': ?page,
        }),
      ))!;
      for (final f in (j['files'] as List?) ?? const []) {
        out.add((f as Map).cast());
      }
      page = j['nextPageToken'] as String?;
    } while (page != null && page.isNotEmpty);
    return out;
  }

  static String _mime(String name) {
    final dot = name.lastIndexOf('.');
    return switch (dot < 0 ? '' : name.substring(dot + 1).toLowerCase()) {
      'pdf' => 'application/pdf',
      'json' => 'application/json',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => 'application/octet-stream',
    };
  }

  static Map<String, Object?> _meta(String? id, String parent, String name) =>
      id == null
      ? {
          'name': name,
          'parents': [parent],
        }
      : const {};

  static Uri _uploadUri(String? id, String type) => uri(
    '$uploadApi/files${id == null ? '' : '/$id'}',
    {'uploadType': type, 'fields': fields},
  );

  /// Makes file [name] in [parent] (no [id]) or replaces file [id], in one
  /// request. Returns the file.
  Future<Map<String, Object?>> multipart(
    String? id,
    String parent,
    String name,
    List<int> bytes,
  ) async {
    final rnd = Random.secure();
    final b = 'encore${List.generate(24, (_) => rnd.nextInt(10)).join()}';
    final body = BytesBuilder(copy: false)
      ..add(
        utf8.encode(
          '--$b\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n'
          '${jsonEncode(_meta(id, parent, name))}\r\n'
          '--$b\r\nContent-Type: ${_mime(name)}\r\n\r\n',
        ),
      )
      ..add(bytes)
      ..add(utf8.encode('\r\n--$b--\r\n'));
    final r = await send(
      id == null ? 'POST' : 'PATCH',
      _uploadUri(id, 'multipart'),
      headers: {'Content-Type': 'multipart/related; boundary=$b'},
      body: body.takeBytes(),
    );
    if (r.statusCode >= 300) await fail(r);
    return _body(r);
  }

  /// Like [multipart], for a big [source]: a resumable upload, read and
  /// sent piece by piece.
  Future<Map<String, Object?>> resumable(
    String? id,
    String parent,
    String name,
    File source,
  ) async {
    final len = await source.length();
    final init = await send(
      id == null ? 'POST' : 'PATCH',
      _uploadUri(id, 'resumable'),
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
        'X-Upload-Content-Type': _mime(name),
        'X-Upload-Content-Length': '$len',
      },
      body: utf8.encode(jsonEncode(_meta(id, parent, name))),
    );
    if (init.statusCode >= 300) await fail(init);
    await init.stream.drain<void>();
    final location = init.headers['location'] ?? '';
    if (location.isEmpty) {
      throw const DriveError(DriveProblem.status, detail: 'no upload session');
    }
    return _resume(Uri.parse(location), source, len);
  }

  /// Sends [source] to an upload [session]; after a failed piece, asks the
  /// session how much arrived and carries on from there.
  Future<Map<String, Object?>> _resume(
    Uri session,
    File source,
    int len,
  ) async {
    final file = await source.open();
    try {
      var offset = 0;
      // The most that arrived so far, and the tries since then.
      var most = 0;
      var failures = 0;
      var ask = false;
      while (true) {
        final http.StreamedResponse r;
        try {
          if (!ask) {
            final n = min(chunkSize, len - offset);
            await file.setPosition(offset);
            r = await send(
              'PUT',
              session,
              headers: {
                'Content-Range': 'bytes $offset-${offset + n - 1}/$len',
              },
              body: await file.read(n),
              tries: 1,
            );
          } else {
            r = await send(
              'PUT',
              session,
              headers: {'Content-Range': 'bytes */$len'},
              body: const [],
              tries: 1,
            );
          }
        } on DriveError catch (e) {
          if (e.problem != DriveProblem.unreachable || ++failures >= _tries) {
            rethrow;
          }
          ask = true;
          await wait(failures - 1);
          continue;
        }
        final s = r.statusCode;
        if (s == 308) {
          await r.stream.drain<void>();
          final range = r.headers['range'] ?? '';
          offset = range.isEmpty ? 0 : int.parse(range.split('-').last) + 1;
          if (offset > most) {
            most = offset;
            failures = 0;
          } else if (!ask && ++failures >= _tries) {
            throw DriveError(DriveProblem.status, status: s, detail: 'stuck');
          }
          ask = false;
          continue;
        }
        if (s < 300) return await _body(r);
        if ((s >= 500 || s == 429) && ++failures < _tries) {
          ask = true;
          await wait(failures - 1);
          continue;
        }
        await fail(r);
      }
    } finally {
      await file.close();
    }
  }
}
