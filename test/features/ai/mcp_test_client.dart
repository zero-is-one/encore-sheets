import 'dart:convert';
import 'dart:io';

typedef Reply = ({int status, HttpHeaders headers, String body});

/// Small HTTP client for talking to the MCP server in tests.
class McpTestClient {
  McpTestClient(this.base);

  final String base;
  final _http = HttpClient();
  int _id = 0;

  void close() => _http.close(force: true);

  Future<Reply> send(
    String method,
    String path, {
    String? body,
    String? token,
    ContentType? type,
  }) async {
    final req = await _http.openUrl(method, Uri.parse('$base$path'))
      ..followRedirects = false;
    if (token != null) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    req.headers.set(
      HttpHeaders.acceptHeader,
      'application/json, text/event-stream',
    );
    if (body != null) {
      req.headers.contentType = type ?? ContentType.json;
      req.write(body);
    }
    final res = await req.close();
    return (
      status: res.statusCode,
      headers: res.headers,
      body: await utf8.decodeStream(res),
    );
  }

  /// Posts a JSON-RPC request to `/mcp`.
  Future<Reply> rpc(
    String method, {
    Map<String, Object?>? params,
    String? token,
    bool notification = false,
  }) => send(
    'POST',
    '/mcp',
    token: token,
    body: jsonEncode({
      'jsonrpc': '2.0',
      if (!notification) 'id': ++_id,
      'method': method,
      'params': ?params,
    }),
  );

  /// Calls tool [name] and returns its structured result (or the error
  /// text under 'error').
  Future<Map<String, Object?>> tool(
    String name,
    String token, [
    Map<String, Object?> args = const {},
  ]) async {
    final r = await rpc(
      'tools/call',
      token: token,
      params: {'name': name, 'arguments': args},
    );
    final result = ((jsonDecode(r.body) as Map)['result'] as Map)
        .cast<String, Object?>();
    if (result['isError'] == true) {
      return {'error': ((result['content']! as List).first as Map)['text']};
    }
    return (result['structuredContent']! as Map).cast();
  }
}
