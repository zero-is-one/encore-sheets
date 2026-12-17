import 'dart:io';

import 'ai_models.dart';
import 'ai_store.dart';
import 'mcp_http.dart';

/// Links an assistant can download a score's audio from
/// (`/audio/<key>.<ending>`). The key is a long random secret, so the link
/// needs no token: whatever fetches it for the assistant may not have one.
/// It stops working after [minutes], or once the assistant is revoked.
abstract final class AudioLinks {
  static const minutes = 10;
  static const _path = '/audio/';

  static final _links =
      <String, ({File file, String name, AiAssistant by, DateTime until})>{};

  /// What kind of audio [path]'s ending says it is.
  static String mimeOf(String path) =>
      switch (path.split('.').last.toLowerCase()) {
        'mp3' => 'audio/mpeg',
        'm4a' => 'audio/mp4',
        'aac' => 'audio/aac',
        'wav' => 'audio/wav',
        'aif' || 'aiff' => 'audio/aiff',
        'flac' => 'audio/flac',
        'ogg' => 'audio/ogg',
        _ => 'application/octet-stream',
      };

  /// A link to [file], called [name], for [by].
  static String add(
    File file, {
    required String name,
    required AiAssistant by,
  }) {
    final now = DateTime.now();
    _links.removeWhere((_, l) => l.until.isBefore(now));
    final ending = file.path.split('.').last;
    final key = '${randomToken()}.$ending';
    _links[key] = (
      file: file,
      name: '$name.$ending',
      by: by,
      until: now.add(const Duration(minutes: minutes)),
    );
    return '${by.server ?? ''}$_path$key';
  }

  /// Answers [req] if it's for a link; false when it isn't.
  static Future<bool> handle(HttpRequest req) async {
    if (!req.uri.path.startsWith(_path)) return false;
    final link = _links[req.uri.path.substring(_path.length)];
    if (link == null ||
        link.until.isBefore(DateTime.now()) ||
        !AiStore.shared.assistants.contains(link.by) ||
        !link.file.existsSync()) {
      await sendJson(req, 404, {'error': 'Not found, or out of time'});
      return true;
    }
    if (req.method != 'GET') {
      await sendEmpty(req, 405, headers: {'Allow': 'GET'});
      return true;
    }
    final r = req.response
      ..contentLength = await link.file.length()
      ..headers.contentType = ContentType.parse(mimeOf(link.file.path))
      ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
      ..headers.set(
        'Content-Disposition',
        "attachment; filename*=UTF-8''${Uri.encodeComponent(link.name)}",
      );
    await r.addStream(link.file.openRead());
    await r.close();
    return true;
  }
}
