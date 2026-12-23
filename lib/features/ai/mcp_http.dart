import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Largest request body read (assistant requests are small).
const maxBody = 256 * 1024;

/// Largest `/mcp` request read: handwriting is long lists of points.
const maxCall = 8 * 1024 * 1024;

/// A body too large is still taken in this far, so that the answer saying
/// so gets through instead of the connection dropping.
const _maxSkipped = 64 * 1024 * 1024;

Future<void> sendJson(
  HttpRequest req,
  int status,
  Object? body, {
  Map<String, String> headers = const {},
}) async {
  final r = req.response..statusCode = status;
  headers.forEach(r.headers.set);
  r
    ..headers.contentType = ContentType.json
    ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
    ..write(jsonEncode(body));
  await r.close();
}

Future<void> sendHtml(HttpRequest req, int status, String html) async {
  req.response
    ..statusCode = status
    ..headers.contentType = ContentType.html
    ..write(html);
  await req.response.close();
}

/// Empty answer with [status] (202 for notifications, 405…).
Future<void> sendEmpty(
  HttpRequest req,
  int status, {
  Map<String, String> headers = const {},
}) async {
  req.response.statusCode = status;
  headers.forEach(req.response.headers.set);
  await req.response.close();
}

/// The body as text, or null when it's larger than [max].
Future<String?> readBody(HttpRequest req, {int max = maxBody}) async {
  final bytes = BytesBuilder(copy: false);
  var length = 0;
  await for (final chunk in req) {
    length += chunk.length;
    if (length > _maxSkipped) return null;
    if (length <= max) {
      bytes.add(chunk);
    } else {
      bytes.clear();
    }
  }
  if (length > max) return null;
  return utf8.decode(bytes.takeBytes(), allowMalformed: true);
}

/// The body as a JSON object, or null.
Future<Map<String, Object?>?> readJson(HttpRequest req) async {
  try {
    final j = jsonDecode(await readBody(req) ?? '');
    return j is Map ? j.cast<String, Object?>() : null;
  } on FormatException {
    return null;
  }
}
