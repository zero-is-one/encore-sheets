import 'dart:convert';
import 'dart:typed_data';

import 'ai_models.dart';
import 'ai_store.dart';
import 'mcp_http.dart';
import 'mcp_resources.dart';
import 'mcp_tools.dart';

/// MCP's JSON-RPC methods for one authenticated assistant: initialize,
/// ping, tools/list, tools/call, and reading resources ([McpResources]).
/// [handle] returns the response, or null for a notification (which gets
/// none).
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
      "can read its scores' details and setlists, see pictures of their "
      'pages (get_page_image) and what the user marked on them, get their '
      'recordings and audio tracks, make and change setlists, edit '
      'scores\' details, markings, pages, bookmarks and practice settings, '
      'manage categories and libraries, move scores and setlists to the '
      'Trash and back, and back the library up. Unless the user turns it off, you can also '
      'read and change the practice log, and turn logging on when they '
      'want it. Changes take effect at once.\n'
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
      'resources/list' => _result(id, McpResources.list(params)),
      'resources/templates/list' => _result(id, McpResources.templates),
      'resources/read' => await _read(id, params, by),
      _ => _error(id, -32601, 'Method not found: $method'),
    };
  }

  static Future<Map<String, Object?>> _read(
    Object? id,
    Map<String, Object?> params,
    AiAssistant by,
  ) async {
    try {
      return _result(id, await McpResources.read(params, by));
    } on ToolError catch (e) {
      // MCP's code for a resource that isn't there.
      return _error(id, -32002, e.message);
    }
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
        'resources': {'listChanged': false, 'subscribe': false},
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
      final out = {...await McpTools.call('$name', args, by)};
      final png = out.remove(toolImage);
      final audio = out.remove(toolAudio);
      return {
        'content': [
          {'type': 'text', 'text': jsonEncode(out)},
          if (png is Uint8List)
            {
              'type': 'image',
              'data': base64Encode(png),
              'mimeType': 'image/png',
            },
          if (audio is ToolAudio)
            {
              'type': 'audio',
              'data': base64Encode(audio.bytes),
              'mimeType': audio.mime,
            },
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

  static Map<String, Object?> tooLarge() => _error(
    null,
    -32600,
    'Request too large: the most is ${maxCall ~/ (1024 * 1024)} MB. Split it '
    'into several calls, such as fewer markings in each.',
  );
}
