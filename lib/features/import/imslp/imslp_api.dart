import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/known_problem.dart';
import 'imslp_models.dart';
import 'imslp_page.dart';

/// A problem reading IMSLP: no connection, or an answer that wasn't
/// expected ([status], 0 : none).
class ImslpError implements KnownProblem {
  const ImslpError({this.status = 0, this.offline = false});

  final int status;
  final bool offline;

  @override
  String toString() => offline ? 'IMSLP unreachable' : 'IMSLP error $status';
}

/// Searches IMSLP and reads work pages, through the wiki's public API
/// (api.php). Files themselves are downloaded in a web view
/// (ImslpDownloadView): IMSLP checks for a person there.
abstract class ImslpApi {
  /// Works whose page matches [query], best first, redirects followed.
  Future<List<ImslpHit>> search(String query);

  /// The work on [page], with its PDFs.
  Future<ImslpWork> work(String page);
}

class HttpImslpApi implements ImslpApi {
  HttpImslpApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _endpoint = 'https://imslp.org/api.php';

  /// Names the app to IMSLP, as its API etiquette asks.
  static const userAgent = 'EncoreSheets/1.0 (sheet music reader)';

  Future<Map<String, Object?>> _get(Map<String, String> query) async {
    final uri = Uri.parse(_endpoint)
        .replace(queryParameters: {...query, 'format': 'json'});
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: {'User-Agent': userAgent})
          .timeout(const Duration(seconds: 30));
    } on Object {
      throw const ImslpError(offline: true);
    }
    if (res.statusCode != 200) throw ImslpError(status: res.statusCode);
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    if (body is! Map<String, Object?>) {
      throw ImslpError(status: res.statusCode);
    }
    return body;
  }

  @override
  Future<List<ImslpHit>> search(String query) async {
    // The list keeps the ranking; the generator over the same search
    // says which hits are redirects and where they lead.
    final body = await _get({
      'action': 'query',
      'list': 'search',
      'srsearch': query,
      'srnamespace': '0',
      'srlimit': '30',
      'srprop': '',
      'generator': 'search',
      'gsrsearch': query,
      'gsrnamespace': '0',
      'gsrlimit': '30',
      'redirects': '1',
    });
    return parseImslpSearch(body);
  }

  @override
  Future<ImslpWork> work(String page) async {
    final body = await _get({
      'action': 'parse',
      'page': page,
      'prop': 'text',
      'redirects': '1',
      'disabletoc': '1',
    });
    final parse = body['parse'];
    if (parse is! Map) throw const ImslpError(status: 404);
    final title = parse['title'] as String? ?? page;
    final text = parse['text'];
    final html = text is Map ? text['*'] as String? ?? '' : '$text';
    // Big works' pages run to a megabyte: read them off the UI thread.
    return compute(_parse, (title, html));
  }
}

ImslpWork _parse((String, String) p) => parseImslpWork(p.$1, p.$2);

/// The works in a search answer, in rank order, each once: a redirect
/// counts as the page it leads to.
List<ImslpHit> parseImslpSearch(Map<String, Object?> body) {
  final query = body['query'];
  if (query is! Map) return const [];
  final redirects = {
    for (final r in query['redirects'] as List? ?? const [])
      if (r is Map && r['from'] is String && r['to'] is String)
        r['from'] as String: r['to'] as String,
  };
  return {
    for (final s in query['search'] as List? ?? const [])
      if (s is Map && s['title'] is String)
        ImslpHit(redirects[s['title']] ?? s['title'] as String),
  }.toList();
}
