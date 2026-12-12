import 'dart:convert';

import 'ai_models.dart';
import 'ai_store.dart';
import 'mcp_tools.dart';

/// MCP's JSON-RPC methods for one authenticated assistant: initialize,
/// ping, tools/list and tools/call. [handle] returns the response, or null
/// for a notification (which gets none).
abstract final class McpRpc {
  /// Protocol versions this server speaks, newest first.
  static const versions = ['2025-11-25', '2025-06-18', '2025-03-26'];

  static const serverInfo = {
    'name': 'encore-sheets',
    'title': 'Encore Sheets',
    'version': '1.0.0',
  };

  static const instructions =
      "Encore Sheets is a sheet music library on the user's device. You "
      "can read its scores' details and setlists, make and change "
      "setlists, edit scores' details, and back the library up. Changes "
      'take effect at once.\n'
      'Before changing anything already there, call get_backup_status. If '
      "it isn't recent, tell the user and ask whether to back up first "
      '(create_backup). Tools that change things refuse until there is a '
      'recent backup or the user has said to go on without one '
      '(skip_backup). Never set skip_backup without asking.\n'
      'Before changing many scores, say what will change and how many.';

  static Future<Map<String, Object?>?> handle(
    Object? message,
    AiAssistant by,
  ) async {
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
      'tools/call' => _result(id, await _call(params, by)),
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

  static Future<Map<String, Object?>> _call(
    Map<String, Object?> params,
    AiAssistant by,
  ) async {
    final name = params['name'];
    final args = ((params['arguments'] as Map?) ?? const {})
        .cast<String, Object?>();
    try {
      final out = await McpTools.call('$name', args, by);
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
