import 'dart:convert';
import 'dart:io';

/// Largest request body read (assistant requests are small).
const maxBody = 256 * 1024;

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

/// The body as text, or null when it's larger than [maxBody].
Future<String?> readBody(HttpRequest req) async {
  final bytes = <int>[];
  await for (final chunk in req) {
    bytes.addAll(chunk);
    if (bytes.length > maxBody) return null;
  }
  return utf8.decode(bytes, allowMalformed: true);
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
