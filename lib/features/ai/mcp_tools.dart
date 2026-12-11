import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/models/setlist.dart';
import 'ai_models.dart';
import 'ai_store.dart';

/// A tool call the assistant got wrong (unknown id, missing argument…):
/// reported back as a tool error it can correct.
class ToolError implements Exception {
  ToolError(this.message);
  final String message;
}

/// The tools the MCP server offers. They see scores' and setlists'
/// metadata only — never PDFs, ink, recordings or the practice log — and
/// can't change the library: setlists are proposed for the user to
/// approve.
abstract final class McpTools {
  static const _id = {'type': 'integer', 'description': 'Score id'};

  static final List<Map<String, Object?>> definitions = [
    {
      'name': 'list_scores',
      'title': 'List scores',
      'description':
          'Lists scores in the Encore Sheets library: id, title, '
          'composer, genre, key, pages, length in seconds (only when '
          'the user has set it) and tags. Optionally filtered by a '
          'search query.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'query': {
            'type': 'string',
            'description': 'Words to find in title, composer, genre or tags',
          },
          'limit': {'type': 'integer', 'minimum': 1, 'maximum': 500},
        },
      },
      'annotations': {'readOnlyHint': true},
    },
    {
      'name': 'list_setlists',
      'title': 'List setlists',
      'description':
          'Lists saved setlists: id, name, label and length in minutes '
          '(only when every score in it has a length set).',
      'inputSchema': {'type': 'object', 'properties': <String, Object?>{}},
      'annotations': {'readOnlyHint': true},
    },
    {
      'name': 'get_setlist',
      'title': 'Get setlist',
      'description': 'One setlist with its scores in running order.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'id': {'type': 'string', 'description': 'Setlist id'},
        },
        'required': ['id'],
      },
      'annotations': {'readOnlyHint': true},
    },
    {
      'name': 'propose_setlist',
      'title': 'Propose setlist',
      'description':
          'Proposes a new setlist. It is not created until the user '
          'approves it in Encore Sheets; check with get_proposal_status.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'name': {'type': 'string', 'description': 'Setlist name'},
          'score_ids': {
            'type': 'array',
            'items': _id,
            'description': 'Score ids in running order',
          },
          'note': {
            'type': 'string',
            'description': 'Why these pieces, shown to the user',
          },
        },
        'required': ['name', 'score_ids'],
      },
    },
    {
      'name': 'get_proposal_status',
      'title': 'Get proposal status',
      'description':
          'Whether a proposed setlist is pending, approved or discarded.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'proposal_id': {'type': 'string'},
        },
        'required': ['proposal_id'],
      },
      'annotations': {'readOnlyHint': true},
    },
  ];

  /// Runs tool [name] for assistant [by]; the result is sent as JSON.
  static Map<String, Object?> call(
    String name,
    Map<String, Object?> args,
    AiAssistant by,
  ) => switch (name) {
    'list_scores' => _listScores(args),
    'list_setlists' => {
      'setlists': [for (final l in Library.shared.setlists) _setlist(l)],
    },
    'get_setlist' => _getSetlist(args),
    'propose_setlist' => _propose(args, by),
    'get_proposal_status' => _status(args),
    _ => throw ToolError('Unknown tool: $name'),
  };

  static Map<String, Object?> score(Score s) => {
    'id': s.id,
    'title': s.title,
    if (s.composer.isNotEmpty) 'composer': s.composer,
    if (s.era.isNotEmpty) 'genre': s.era,
    if (s.keySignature.isNotEmpty) 'key': s.keySignature,
    'pages': s.pages,
    // Only a length set by hand: a guess from the page count would be
    // passed on to the user as if it were known.
    if (s.seconds != null) 'length_seconds': s.seconds,
    if (s.tags.isNotEmpty) 'tags': s.tags,
  };

  static Map<String, Object?> _listScores(Map<String, Object?> args) {
    final query = (args['query'] as String? ?? '').trim().toLowerCase();
    final limit = ((args['limit'] as num?)?.toInt() ?? 200).clamp(1, 500);
    final words = query.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final found = [
      for (final s in Library.shared.scores)
        if (words.every(
          [
            s.title,
            s.composer,
            s.era,
            s.keySignature,
            ...s.tags,
          ].join(' ').toLowerCase().contains,
        ))
          s,
    ];
    return {
      'total': found.length,
      'scores': [for (final s in found.take(limit)) score(s)],
    };
  }

  static Map<String, Object?> _setlist(Setlist l) => {
    'id': l.id,
    'name': l.name,
    if (l.meta.isNotEmpty) 'label': l.meta,
    if (l.folder.isNotEmpty) 'folder': l.folder,
    'score_count': l.scores.length,
    if (l.scores.isNotEmpty && l.scores.every((s) => s.seconds != null))
      'length_minutes': l.minutes,
  };

  static Map<String, Object?> _getSetlist(Map<String, Object?> args) {
    final id = args['id'];
    final l = id is String ? Library.shared.setlistById(id) : null;
    if (l == null) throw ToolError('No setlist with id "$id"');
    return {
      ..._setlist(l),
      if (l.notes.isNotEmpty) 'notes': l.notes,
      'scores': [
        for (final (i, s) in l.scores.indexed) {'position': i + 1, ...score(s)},
      ],
      if (l.placeholders.isNotEmpty)
        'empty_slots': [
          for (final p in l.placeholders)
            {'position': p.index + 1, 'note': p.note},
        ],
    };
  }

  static Map<String, Object?> _propose(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final name = (args['name'] as String? ?? '').trim();
    if (name.isEmpty) throw ToolError('name is required');
    final raw = args['score_ids'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('score_ids must be a non-empty list of score ids');
    }
    if (raw.length > 200) throw ToolError('At most 200 scores');
    final ids = <int>[];
    final unknown = <Object?>[];
    for (final r in raw) {
      final id = r is num ? r.toInt() : int.tryParse('$r');
      if (id != null && Library.shared.scores.any((s) => s.id == id)) {
        ids.add(id);
      } else {
        unknown.add(r);
      }
    }
    if (unknown.isNotEmpty) {
      throw ToolError(
        'Unknown score ids: ${unknown.join(', ')}. Use list_scores.',
      );
    }
    final p = AiStore.shared.propose(
      name: name.length > 120 ? name.substring(0, 120) : name,
      scoreIds: ids,
      assistant: by.name,
      note: (args['note'] as String? ?? '').trim(),
    );
    return {
      'proposal_id': p.id,
      'status': p.status.name,
      'message':
          'Waiting for approval: the user approves or discards it in '
          'Encore Sheets (Tools › AI connections).',
    };
  }

  static Map<String, Object?> _status(Map<String, Object?> args) {
    final id = args['proposal_id'];
    final p = id is String ? AiStore.shared.proposalById(id) : null;
    if (p == null) throw ToolError('No proposal with id "$id"');
    return {
      'proposal_id': p.id,
      'name': p.name,
      'status': p.status.name,
      if (p.setlistId != null) 'setlist_id': p.setlistId,
    };
  }
}
