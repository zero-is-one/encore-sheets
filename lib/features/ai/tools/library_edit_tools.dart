import '../../../core/library/library.dart';
import '../../../core/models/music_library.dart';
import '../../../core/values/value_match.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

/// Making, renaming and deleting libraries (separate collections), and
/// which of them scores are in. The library the app shows stays the one the
/// user chose.
abstract final class LibraryEditTools {
  static const maxScores = 500;

  static final all = [
    McpTool(
      name: 'create_library',
      title: 'Create library',
      description:
          'Makes a new, empty library. Put scores in it with '
          'change_score_libraries.',
      properties: {'name': Schema.string('Library name')},
      required: ['name'],
      run: _create,
    ),
    McpTool(
      name: 'rename_library',
      title: 'Rename library',
      description:
          'Gives a library another name. Needs a recent backup: see '
          'get_backup_status.',
      properties: {
        'library': Schema.string('Its name now'),
        'new_name': Schema.text,
        'skip_backup': Schema.skipBackup,
      },
      required: ['library', 'new_name'],
      destructive: true,
      run: _rename,
    ),
    McpTool(
      name: 'delete_library',
      title: 'Delete library',
      description:
          'Deletes a library and its categories, on every synced device. '
          'Its scores and setlists stay, in All Libraries and any others '
          'they are in. The last library can\'t be deleted. Confirm with '
          'the user first. Needs a recent backup: see get_backup_status.',
      properties: {
        'library': Schema.string('Library name'),
        'skip_backup': Schema.skipBackup,
      },
      required: ['library'],
      destructive: true,
      run: _delete,
    ),
    const McpTool(
      name: 'change_score_libraries',
      title: 'Change which libraries scores are in',
      description:
          'Puts scores in libraries (add) and takes them out of others '
          '(remove), by library name. To move scores, add the new library '
          'and remove the old one. A score can be in several; one in none '
          'still shows in All Libraries. Needs a recent backup: see '
          'get_backup_status.',
      properties: {
        'score_ids': {
          'type': 'array',
          'maxItems': maxScores,
          'items': Schema.scoreId,
        },
        'add': Schema.strings,
        'remove': Schema.strings,
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_ids'],
      destructive: true,
      run: _move,
    ),
  ];

  /// The name in [key], free to use for a library other than [but].
  static String _newName(
    Map<String, Object?> args,
    String key, [
    MusicLibrary? but,
  ]) {
    final name = args.requiredText(key);
    if (name.length > 60) throw ToolError('$key is too long');
    if (Library.shared.libraries.any(
      (l) => l.uid != but?.uid && sameValue(libraryName(l), name),
    )) {
      throw ToolError('There is already a library "$name"');
    }
    return name;
  }

  static Map<String, Object?> _all() {
    final library = Library.shared;
    return {
      'libraries': [
        for (final l in library.libraries)
          {
            'name': libraryName(l),
            'scores': library.scoresInLibrary(l.uid).length,
          },
      ],
    };
  }

  static Map<String, Object?> _create(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final name = _newName(args, 'name');
    final library = Library.shared;
    library.batch(() {
      // Adding one shows it: back to what the user was looking at.
      final shown = library.current;
      library
        ..addLibrary(name)
        ..switchLibrary(shown);
    });
    AiStore.shared.report(by, AiActivityKind.librariesChanged);
    return {'created': name, ..._all()};
  }

  static Map<String, Object?> _rename(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final l = libraryNamed(args.requiredText('library'));
    final name = _newName(args, 'new_name', l);
    BackupTools.guard(args, by);
    Library.shared.renameLibrary(l.uid, name);
    AiStore.shared.report(by, AiActivityKind.librariesChanged);
    return {'renamed': name, ..._all()};
  }

  static Map<String, Object?> _delete(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final l = libraryNamed(args.requiredText('library'));
    if (Library.shared.hasOneLibrary) {
      throw ToolError('The last library can\'t be deleted');
    }
    BackupTools.guard(args, by);
    Library.shared.deleteLibrary(l.uid);
    AiStore.shared.report(by, AiActivityKind.librariesChanged);
    return {'deleted': libraryName(l), ..._all()};
  }

  static Map<String, Object?> _move(Map<String, Object?> args, AiAssistant by) {
    final ids = args.scoreIds('score_ids') ?? const [];
    if (ids.isEmpty) throw ToolError('score_ids must list at least one');
    if (ids.length > maxScores) throw ToolError('At most $maxScores scores');
    final library = Library.shared;
    if (library.hasOneLibrary) {
      throw ToolError(
        'There is only one library, which holds every score. Make another '
        'with create_library first.',
      );
    }
    Set<String> named(String key) => {
      for (final n in args.texts(key) ?? const <String>[]) libraryNamed(n).uid,
    };
    final add = named('add');
    final remove = named('remove');
    if (add.isEmpty && remove.isEmpty) throw ToolError('Give add or remove');
    if (add.any(remove.contains)) {
      throw ToolError('A library is in both add and remove');
    }
    BackupTools.guard(args, by);
    library.batch(() {
      for (final uid in add) {
        library.setScoresInLibrary(ids, uid, on: true);
      }
      for (final uid in remove) {
        library.setScoresInLibrary(ids, uid, on: false);
      }
    });
    AiStore.shared.report(by, AiActivityKind.scoresChanged, count: ids.length);
    return {'changed': ids.length, ..._all()};
  }
}
