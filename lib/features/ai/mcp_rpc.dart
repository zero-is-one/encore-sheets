import 'dart:convert';

import 'ai_models.dart';
import 'ai_store.dart';
import 'mcp_tools.dart';

/// MCP's JSON-RPC methods for one authenticated assistant: initialize,
/// ping, tools/list and tools/call. Returns the response, or null for a
/// notification (which gets none).
abstract final class McpRpc {
  /// Protocol versions this server speaks, newest first.
  static const versions = ['2025-11-25', '2025-06-18', '2025-03-26'];

  static const serverInfo = {
    'name': 'encore-sheets',
    'title': 'Encore Sheets',
    'version': '1.0.0',
  };

  static const instructions =
      'Encore Sheets is a sheet music library. You can list scores and '
      'setlists and propose new setlists. Proposals are only created when '
      'the user approves them in the app.';

  static Map<String, Object?>? handle(Object? message, AiAssistant by) {
    if (message is! Map) return _error(null, -32600, 'Invalid request');
    final m = message.cast<String, Object?>();
    final id = m['id'];
    final method = m['method'];
    if (method is! String) {
      // A response to a request we never sent: nothing to say.
      return m.containsKey('result') || m.containsKey('error')
          ? null
          : _error(id, -32600, 'Invalid request');
    }
    if (id == null) return null; // notifications/initialized and others
    final params = ((m['params'] as Map?) ?? const {}).cast<String, Object?>();
    return switch (method) {
      'initialize' => _result(id, _initialize(params, by)),
      'ping' => _result(id, const <String, Object?>{}),
      'tools/list' => _result(id, {'tools': McpTools.definitions}),
      'tools/call' => _result(id, _call(params, by)),
      _ => _error(id, -32601, 'Method not found: $method'),
    };
  }

  static Map<String, Object?> _initialize(
    Map<String, Object?> params,
    AiAssistant by,
  ) {
    final asked = params['protocolVersion'];
    final client = ((params['clientInfo'] as Map?) ?? const {})
        .cast<String, Object?>();
    final name = (client['title'] ?? client['name']) as String?;
    // Claude Desktop calls itself "claude-ai".
    AiStore.shared.seen(
      by,
      name: name == 'claude-ai' ? 'Claude Desktop' : name,
    );
    return {
      'protocolVersion': versions.contains(asked) ? asked : versions.first,
      'capabilities': {
        'tools': {'listChanged': false},
      },
      'serverInfo': serverInfo,
      'instructions': instructions,
    };
  }

  static Map<String, Object?> _call(
    Map<String, Object?> params,
    AiAssistant by,
  ) {
    final name = params['name'];
    final args = ((params['arguments'] as Map?) ?? const {})
        .cast<String, Object?>();
    try {
      final out = McpTools.call('$name', args, by);
      return {
        'content': [
          {'type': 'text', 'text': jsonEncode(out)},
        ],
        'structuredContent': out,
        'isError': false,
      };
    } on ToolError catch (e) {
      return {
        'content': [
          {'type': 'text', 'text': e.message},
        ],
        'isError': true,
      };
    }
  }

  static Map<String, Object?> _result(Object? id, Object? result) => {
    'jsonrpc': '2.0',
    'id': id,
    'result': result,
  };

  static Map<String, Object?> _error(Object? id, int code, String message) => {
    'jsonrpc': '2.0',
    'id': id,
    'error': {'code': code, 'message': message},
  };

  static Map<String, Object?> parseError() =>
      _error(null, -32700, 'Parse error');
}
