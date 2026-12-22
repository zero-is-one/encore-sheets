import 'dart:convert';
import 'dart:typed_data';

import '../../core/library/library.dart';
import 'ai_models.dart';
import 'mcp_tools.dart';
import 'tools/bookmark_tools.dart';
import 'tools/page_tools.dart';
import 'tools/tool_kit.dart';

/// MCP resources: the library's scores, setlists and pages by address, so
/// a client can attach one to a conversation without a tool call.
///
/// - `encore://library`: the library summary.
/// - `encore://setlist/<id>`: a setlist with its scores in order.
/// - `encore://score/<id>`: a score's details and bookmarks.
/// - `encore://score/<id>/page/<n>`: page n (1-based) as a PNG.
abstract final class McpResources {
  static const scheme = 'encore://';
  static const _pageSize = 200;

  static const templates = {
    'resourceTemplates': [
      {
        'uriTemplate': '${scheme}score/{id}',
        'name': 'score',
        'title': 'Score',
        'description': 'A score\'s details and bookmarks',
        'mimeType': 'application/json',
      },
      {
        'uriTemplate': '${scheme}score/{id}/page/{page}',
        'name': 'score-page',
        'title': 'Score page',
        'description': 'One page of a score as printed (1-based), as a PNG',
        'mimeType': 'image/png',
      },
      {
        'uriTemplate': '${scheme}setlist/{id}',
        'name': 'setlist',
        'title': 'Setlist',
        'description': 'A setlist with its scores in running order',
        'mimeType': 'application/json',
      },
    ],
  };

  /// resources/list: the library, every setlist, then the scores, a page
  /// at a time ([_pageSize]); the cursor is where the next page starts.
  static Map<String, Object?> list(Map<String, Object?> params) {
    final start = int.tryParse('${params['cursor'] ?? 0}') ?? 0;
    final library = Library.shared;
    final all = [
      {
        'uri': '${scheme}library',
        'name': 'library',
        'title': 'Library summary',
        'mimeType': 'application/json',
      },
      for (final l in library.setlists)
        {
          'uri': '${scheme}setlist/${l.id}',
          'name': 'setlist-${l.id}',
          'title': 'Setlist: ${l.name}',
          'mimeType': 'application/json',
        },
      for (final s in library.scores)
        {
          'uri': '${scheme}score/${s.id}',
          'name': 'score-${s.id}',
          'title': s.title,
          if (s.composer.isNotEmpty) 'description': s.composer,
          'mimeType': 'application/json',
        },
    ];
    final from = start.clamp(0, all.length);
    final to = (from + _pageSize).clamp(0, all.length);
    return {
      'resources': all.sublist(from, to),
      if (to < all.length) 'nextCursor': '$to',
    };
  }

  /// resources/read: the contents at [params]' uri. Throws [ToolError]
  /// for an address that names nothing.
  static Future<Map<String, Object?>> read(
    Map<String, Object?> params,
    AiAssistant by,
  ) async {
    final uri = '${params['uri'] ?? ''}';
    if (!uri.startsWith(scheme)) throw ToolError('Unknown resource: $uri');
    final parts = uri.substring(scheme.length).split('/');
    Map<String, Object?> json(Map<String, Object?> data) => {
      'contents': [
        {'uri': uri, 'mimeType': 'application/json', 'text': jsonEncode(data)},
      ],
    };
    Future<Map<String, Object?>> tool(String name, Map<String, Object?> a) =>
        McpTools.call(name, a, by);
    switch (parts) {
      case ['library']:
        return json(await tool('library_summary', const {}));
      case ['setlist', final id]:
        return json(await tool('get_setlist', {'id': id}));
      case ['score', final id]:
        final s = {'id': id}.score('id', trashed: true);
        return json({
          ...await tool('get_score', {'id': s.id}),
          'bookmarks': BookmarkTools.list(s)['bookmarks'],
        });
      case ['score', final id, 'page', final page]:
        final s = {'id': id}.score('id', trashed: true);
        final n = int.tryParse(page);
        if (n == null || n < 1) throw ToolError('No page $page');
        final out = await PageTools.image(s, page: n);
        return {
          'contents': [
            {
              'uri': uri,
              'mimeType': 'image/png',
              'blob': base64Encode(out[toolImage]! as Uint8List),
            },
          ],
        };
    }
    throw ToolError('Unknown resource: $uri');
  }
}
