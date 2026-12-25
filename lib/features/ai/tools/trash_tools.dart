import '../../../core/library/earlier_versions.dart';
import '../../../core/library/library.dart';
import '../../reader/marks/bookmark_items.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'setlist_tools.dart';
import 'tool_kit.dart';

/// The Trash: moving scores there, seeing what's in it, and bringing
/// scores and setlists back (delete_setlist moves setlists there). Nothing here empties it: erasing for good stays the
/// user's to do (or happens [Library.keepDays] days after deleting).
abstract final class TrashTools {
  static const maxScores = 500;

  static final all = [
    const McpTool(
      name: 'trash_scores',
      title: 'Move scores to the Trash',
      description:
          'Moves scores to the Trash, with the pieces made from their '
          'bookmarks. The user can recover them for '
          '${Library.keepDays} days (restore_scores, or the Trash in the '
          'app); after that they are erased. Say which scores and how many '
          'before calling. Needs a recent backup: see get_backup_status.',
      properties: {
        'ids': {
          'type': 'array',
          'maxItems': maxScores,
          'items': Schema.scoreId,
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['ids'],
      destructive: true,
      run: _trash,
    ),
    McpTool(
      name: 'list_trash',
      title: 'List the Trash',
      description:
          'Scores and setlists in the Trash, most recently deleted first: '
          'id, title or name, when deleted and days left before they are '
          'erased. '
          'earlier_versions lists scores as they were before their pages '
          'were changed; only the user can restore those, in Tools › Trash.',
      readOnly: true,
      run: (_, _) => _list(),
    ),
    const McpTool(
      name: 'restore_scores',
      title: 'Recover scores from the Trash',
      description:
          'Brings scores back from the Trash by their id in list_trash. A '
          'piece from a book brings its book back too; a book brings back '
          'the pieces deleted with it.',
      properties: {
        'ids': {
          'type': 'array',
          'maxItems': maxScores,
          'items': Schema.scoreId,
        },
      },
      required: ['ids'],
      run: _restore,
    ),
    McpTool(
      name: 'restore_setlist',
      title: 'Recover a setlist from the Trash',
      description:
          'Brings a setlist back from the Trash by its id in list_trash, '
          'with its running order and notes. Its scores are not changed: '
          'any in the Trash stay there (restore_scores).',
      properties: {'id': Schema.string('Setlist id in list_trash')},
      required: ['id'],
      run: _restoreSetlist,
    ),
  ];

  static Map<String, Object?> _trash(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final ids = args.scoreIds('ids');
    if (ids == null || ids.isEmpty) {
      throw ToolError('ids must list at least one score');
    }
    if (ids.length > maxScores) throw ToolError('At most $maxScores scores');
    BackupTools.guard(args, by);
    final library = Library.shared;
    final before = library.trash.length;
    library.trashScores(ids);
    final moved = library.trash.length - before;
    AiStore.shared.report(by, AiActivityKind.scoresTrashed, count: moved);
    return {
      'trashed': moved,
      'message':
          'Recoverable from the Trash for ${Library.keepDays} days '
          '(restore_scores).',
    };
  }

  static Map<String, Object?> _list() {
    final now = DateTime.now();
    final trash = Library.shared.trash;
    int left(DateTime since) =>
        (Library.keepDays - now.difference(since).inDays).clamp(
          0,
          Library.keepDays,
        );
    return {
      'count': trash.length,
      'scores': [
        for (final t in trash)
          {
            'id': t.score.id,
            'title': t.score.title,
            if (t.score.composer.isNotEmpty) 'composer': t.score.composer,
            'deleted': day(t.deletedAt),
            'days_left': left(t.keptSince),
          },
      ],
      'setlists': [
        for (final t in Library.shared.trashedSetlists)
          {
            'id': t.setlist.id,
            'name': t.setlist.name,
            'scores': t.setlist.scoreIds.length,
            'deleted': day(t.deletedAt),
            'days_left': left(t.keptSince),
          },
      ],
      'earlier_versions': [
        for (final v in EarlierVersions.shared.all)
          {
            'score_id': ?Library.shared.scoreByUid(v.uid)?.id,
            'title': v.title,
            'changed': day(v.changedAt),
            'pages': v.pages,
            'days_left': left(v.keptSince),
          },
      ],
    };
  }

  static Map<String, Object?> _restoreSetlist(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final library = Library.shared;
    final id = args.text('id') ?? '';
    if (!library.isSetlistTrashed(id)) {
      throw ToolError('Not in the Trash: $id. Use list_trash.');
    }
    library.recoverSetlist(id);
    final l = library.setlistById(id)!;
    AiStore.shared.report(by, AiActivityKind.setlistRestored, name: l.name);
    return SetlistTools.get(l);
  }

  static Map<String, Object?> _restore(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final raw = args['ids'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('ids must list at least one score');
    }
    final library = Library.shared;
    final ids = <int>[];
    final unknown = <Object?>[];
    for (final r in raw) {
      final id = r is num ? r.toInt() : int.tryParse('$r');
      if (id != null && library.isTrashed(id)) {
        ids.add(id);
      } else {
        unknown.add(r);
      }
    }
    if (unknown.isNotEmpty) {
      throw ToolError(
        'Not in the Trash: ${unknown.join(', ')}. Use list_trash.',
      );
    }
    final before = library.trash.length;
    library.batch(() {
      for (final id in ids) {
        recoverScore(id);
      }
    });
    final back = before - library.trash.length;
    AiStore.shared.report(by, AiActivityKind.scoresRestored, count: back);
    return {
      'recovered': back,
      'scores': [
        for (final id in ids)
          if (library.tryById(id) case final s?) scoreJson(s),
      ],
    };
  }
}
