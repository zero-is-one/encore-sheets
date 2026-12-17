import '../../../core/library/library.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'setlist_tools.dart';
import 'tool_kit.dart';

/// Quick changes to setlists: adding and taking out scores, copying one,
/// and deleting one. All but the copy wait for a backup
/// ([BackupTools.guard]).
abstract final class SetlistEditTools {
  static const _ids = {'type': 'array', 'items': Schema.scoreId};
  static final _id = Schema.string('Setlist id');

  static final all = [
    McpTool(
      name: 'add_to_setlist',
      title: 'Add to setlist',
      description:
          'Adds scores to the end of a setlist, skipping ones already in '
          'it. Needs a recent backup: see get_backup_status.',
      properties: {
        'id': _id,
        'score_ids': _ids,
        'skip_backup': Schema.skipBackup,
      },
      required: ['id', 'score_ids'],
      destructive: true,
      run: _add,
    ),
    McpTool(
      name: 'remove_from_setlist',
      title: 'Remove from setlist',
      description:
          'Takes scores out of a setlist (every time they appear). The '
          'scores stay in the library. Needs a recent backup: see '
          'get_backup_status.',
      properties: {
        'id': _id,
        'score_ids': _ids,
        'skip_backup': Schema.skipBackup,
      },
      required: ['id', 'score_ids'],
      destructive: true,
      run: _remove,
    ),
    McpTool(
      name: 'duplicate_setlist',
      title: 'Duplicate setlist',
      description:
          'Copies a setlist under a new name (default: its name + '
          '"copy"). The original is left as it is.',
      properties: {'id': _id, 'name': Schema.string('Name for the copy')},
      required: ['id'],
      run: _duplicate,
    ),
    McpTool(
      name: 'delete_setlist',
      title: 'Delete setlist',
      description:
          'Moves a setlist to the Trash, on every synced device (its scores '
          'stay in the library). The user can recover it for '
          '${Library.keepDays} days (restore_setlist, or the Trash in the '
          'app); after that it is erased. Confirm with the user first. Needs '
          'a recent backup: see get_backup_status.',
      properties: {'id': _id, 'skip_backup': Schema.skipBackup},
      required: ['id'],
      destructive: true,
      run: _delete,
    ),
  ];

  static List<int> _scoreIds(Map<String, Object?> args) {
    final ids = args.scoreIds('score_ids') ?? const [];
    if (ids.isEmpty) throw ToolError('score_ids must list at least one score');
    return ids;
  }

  static Map<String, Object?> _add(Map<String, Object?> args, AiAssistant by) {
    final l = args.setlist('id');
    final ids = _scoreIds(args);
    BackupTools.guard(args, by);
    final library = Library.shared..addToSetlist(l.id, ids);
    final skipped = [
      for (final id in ids.toSet())
        if (l.scoreIds.contains(id)) id,
    ];
    final saved = library.setlistById(l.id)!;
    AiStore.shared.report(by, AiActivityKind.setlistChanged, name: saved.name);
    return {
      ...SetlistTools.get(saved),
      if (skipped.isNotEmpty) 'already_in_it': skipped,
    };
  }

  static Map<String, Object?> _remove(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final l = args.setlist('id');
    final ids = _scoreIds(args);
    final absent = [
      for (final id in ids.toSet())
        if (!l.scoreIds.contains(id)) id,
    ];
    if (absent.length == ids.toSet().length) {
      throw ToolError('None of those scores are in this setlist');
    }
    BackupTools.guard(args, by);
    final library = Library.shared;
    library.batch(() {
      for (final id in ids.toSet()) {
        library.removeFromSetlist(l.id, id);
      }
    });
    final saved = library.setlistById(l.id)!;
    AiStore.shared.report(by, AiActivityKind.setlistChanged, name: saved.name);
    return {
      ...SetlistTools.get(saved),
      if (absent.isNotEmpty) 'not_in_it': absent,
    };
  }

  static Map<String, Object?> _duplicate(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final l = args.setlist('id');
    final library = Library.shared;
    var copy = library.duplicateSetlist(l);
    final name = args.text('name');
    if (name != null && name.isNotEmpty) {
      copy = library.saveSetlist(
        copy.copyWith(name: name.length > 120 ? name.substring(0, 120) : name),
      );
    }
    AiStore.shared.report(by, AiActivityKind.setlistMade, name: copy.name);
    return SetlistTools.get(copy);
  }

  static Map<String, Object?> _delete(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final l = args.setlist('id');
    BackupTools.guard(args, by);
    Library.shared.deleteSetlist(l.id);
    AiStore.shared.report(by, AiActivityKind.setlistTrashed, name: l.name);
    return {
      'deleted': l.id,
      'name': l.name,
      'message':
          'Recoverable from the Trash for ${Library.keepDays} days '
          '(restore_setlist).',
    };
  }
}
