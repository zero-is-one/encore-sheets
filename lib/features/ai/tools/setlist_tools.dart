import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/setlist.dart';
import '../../../core/models/setlist_note.dart';
import '../../../core/models/setlist_rearrange.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

/// Setlists: reading them, making new ones, and changing one (which
/// waits for a backup, see [BackupTools.guard]).
abstract final class SetlistTools {
  static const _ids = {
    'type': 'array',
    'items': Schema.scoreId,
    'description': 'Score ids in running order (a score may repeat)',
  };

  static const _folderHelp =
      'Folder to put it in. A folder inside another is written as a path: '
      '"Weddings › 2027"';

  static final all = [
    McpTool(
      name: 'list_setlists',
      title: 'List setlists',
      description:
          'Lists saved setlists: id, name, label, folder, length in minutes '
          '(only when every score in it has a length set), and when last '
          'played.',
      readOnly: true,
      run: (_, _) => {
        'setlists': [for (final l in Library.shared.setlists) setlistJson(l)],
      },
    ),
    McpTool(
      name: 'get_setlist',
      title: 'Get setlist',
      description: 'One setlist with its scores in running order.',
      properties: {'id': Schema.string('Setlist id')},
      required: ['id'],
      readOnly: true,
      run: (args, _) => get(args.setlist('id')),
    ),
    McpTool(
      name: 'create_setlist',
      title: 'Create setlist',
      description:
          'Makes a new setlist in Encore Sheets. It changes nothing '
          'already there.',
      properties: {
        'name': Schema.string('Setlist name'),
        'score_ids': _ids,
        'label': Schema.string('Short label under the name ("Apr 12")'),
        'folder': Schema.string(_folderHelp),
        'notes': Schema.string('Notes for the player'),
        'empty_slots': {
          'type': 'array',
          'description':
              'Slots still waiting for a piece ("Hymn TBC"), at 1-based '
              'positions in the running order; the scores fill the rest.',
          'items': {
            'type': 'object',
            'properties': {
              'position': {'type': 'integer', 'minimum': 1},
              'note': Schema.text,
            },
            'required': ['position'],
          },
        },
      },
      required: ['name'],
      run: _create,
    ),
    McpTool(
      name: 'update_setlist',
      title: 'Update setlist',
      description:
          'Changes a setlist: its name, label, folder, notes, or its '
          'scores (score_ids replaces the whole running order). Needs a '
          'recent backup: see get_backup_status.',
      properties: {
        'id': Schema.string('Setlist id'),
        'name': Schema.text,
        'label': Schema.text,
        'folder': Schema.string(_folderHelp),
        'notes': Schema.text,
        'score_ids': _ids,
        'skip_backup': Schema.skipBackup,
      },
      required: ['id'],
      destructive: true,
      run: _update,
    ),
  ];

  /// Scores and empty slots are numbered together, as the running order
  /// (and 'create_setlist') has them.
  static Map<String, Object?> get(Setlist l) {
    final rows = _rows(l);
    return {
      ...setlistJson(l),
      if (l.notes.isNotEmpty) 'notes': l.notes,
      'scores': [
        for (final (i, e) in rows.indexed)
          if (e.score case final s?)
            {
              'position': i + 1,
              ...scoreJson(s),
              if (_notesAt(l, e.slot) case final notes when notes.isNotEmpty)
                'notes_in_setlist': notes,
            },
      ],
      if (_texts(l, null) case final more when more.isNotEmpty)
        'more_notes': more,
      if (l.placeholders.isNotEmpty)
        'empty_slots': [
          for (final (i, e) in rows.indexed)
            if (e.empty case final p?) {'position': i + 1, 'note': p.note},
        ],
    };
  }

  /// The running order without scores that are in the Trash.
  static List<({int slot, Score? score, SetlistPlaceholder? empty})> _rows(
    Setlist l,
  ) {
    var next = 0;
    return [
      for (final e in l.runningOrder)
        if (e.slot case final empty?)
          (slot: -1, score: null, empty: empty)
        else if ((next++, Library.shared.liveScore(e.scoreId!)) case (
          final slot,
          final score?,
        ))
          (slot: slot, score: score, empty: null),
    ];
  }

  /// What the notes say about the piece at [slot].
  static List<String> _notesAt(Setlist l, int slot) {
    final place = l.placeAt(slot);
    return place == null ? const [] : _texts(l, place);
  }

  static List<String> _texts(Setlist l, SetlistPlace? place) => [
    for (final n in l.stickies)
      if (n.place == place) n.text,
  ];

  static String _name(String name) =>
      name.length > 120 ? name.substring(0, 120) : name;

  static Map<String, Object?> _create(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final name = _name(args.requiredText('name'));
    final ids = args.scoreIds('score_ids') ?? const [];
    final slots = _slots(args['empty_slots'], ids.length);
    if (ids.isEmpty && slots.isEmpty) {
      throw ToolError('Give score_ids, empty_slots or both');
    }
    if (ids.length > 300) throw ToolError('At most 300 scores');
    final made = Library.shared.saveSetlist(
      Setlist(
        id: 'new',
        name: name,
        meta: args.text('label') ?? '',
        folder: args.text('folder') ?? '',
        notes: args.text('notes') ?? '',
        scoreIds: ids,
        placeholders: slots,
      ),
    );
    AiStore.shared.report(by, AiActivityKind.setlistMade, name: made.name);
    return get(made);
  }

  /// Empty slots from [raw] ({position, note}, 1-based positions), with
  /// [scores] scores around them.
  static List<SetlistPlaceholder> _slots(Object? raw, int scores) {
    if (raw == null) return const [];
    if (raw is! List) throw ToolError('empty_slots must be a list');
    if (raw.length > 100) throw ToolError('At most 100 empty slots');
    final total = scores + raw.length;
    final out = <int, SetlistPlaceholder>{};
    for (final (i, r) in raw.indexed) {
      if (r is! Map) throw ToolError('empty_slots[$i] must be an object');
      final slot = r.cast<String, Object?>();
      final at = slot.integer('position', min: 1, max: total);
      if (at == null) throw ToolError('empty_slots[$i] needs a position');
      if (out.containsKey(at - 1)) {
        throw ToolError('Two empty slots at position $at');
      }
      out[at - 1] = (index: at - 1, note: slot.text('note') ?? '');
    }
    return out.values.toList()..sort((a, b) => a.index.compareTo(b.index));
  }

  static Map<String, Object?> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final l = args.setlist('id');
    final ids = args.scoreIds('score_ids');
    if (ids != null && ids.isEmpty) {
      throw ToolError('score_ids must list at least one score');
    }
    BackupTools.guard(args, by);
    final saved = Library.shared.saveSetlist(
      l.copyWith(
        name: switch (args.text('name')) {
          final n? when n.isNotEmpty => _name(n),
          _ => null,
        },
        meta: args.text('label'),
        folder: args.text('folder'),
        notes: args.text('notes'),
        scoreIds: ids == null ? null : l.keepingTrashed(ids),
        // Empty slots sit at running-order positions a new order loses.
        placeholders: ids == null ? null : const [],
        waiting: ids == null ? null : const {},
      ),
    );
    AiStore.shared.report(by, AiActivityKind.setlistChanged, name: saved.name);
    return get(saved);
  }
}
