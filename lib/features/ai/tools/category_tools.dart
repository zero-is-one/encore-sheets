import '../../../core/library/library.dart';
import '../../../core/models/score_category.dart';
import '../../../core/values/value_match.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'tool_kit.dart';

/// Making categories and adding values to them. Both only add, so they
/// don't wait for a backup; scores get values with update_scores.
abstract final class CategoryTools {
  /// The argument that names the library.
  static final library = Schema.string(
    'Library name; needed only when there are several (list_libraries)',
  );

  static final all = [
    McpTool(
      name: 'create_category',
      title: 'Create category',
      description:
          'Makes a category scores can be sorted by, like "Instrument" or '
          '"Season", with its first values. Give scores values with '
          'update_scores.',
      properties: {
        'name': Schema.string('Category name'),
        'values': Schema.strings,
        'single': {
          'type': 'boolean',
          'description': 'A score has one value at most (default: several)',
        },
        'library': library,
      },
      required: ['name'],
      run: _create,
    ),
    McpTool(
      name: 'add_category_values',
      title: 'Add category values',
      description:
          'Adds values to a category (ones it already has are skipped).',
      properties: {
        'category': Schema.string('Category name'),
        'values': Schema.strings,
        'library': library,
      },
      required: ['category', 'values'],
      run: _addValues,
    ),
  ];

  /// The uid of the library [args] names, or the one categories are
  /// edited in when there's only one (or one is chosen in the app).
  static String _libraryUid(Map<String, Object?> args) {
    final library = Library.shared;
    final name = args.text('library');
    if (name != null && name.isNotEmpty) {
      return libraryNamed(name).uid;
    }
    return library.categoriesLibrary?.uid ??
        (throw ToolError('There are several libraries: give library.'));
  }

  /// The category [args] names (under `category`), and its library's uid.
  static (String, ScoreCategory) named(Map<String, Object?> args) {
    final name = args.requiredText('category');
    final lib = _libraryUid(args);
    final c = Library.shared
        .categoriesOf(lib)
        .where((c) => sameValue(c.name, name))
        .firstOrNull;
    if (c == null) {
      throw ToolError('No category "$name". Use list_categories.');
    }
    return (lib, c);
  }

  /// What the tools say about category [uid].
  static Map<String, Object?> json(String libraryUid, String uid) {
    final c = Library.shared
        .categoriesOf(libraryUid)
        .firstWhere((c) => c.uid == uid);
    return {'name': c.name, if (c.single) 'single': true, 'values': c.values};
  }

  static Map<String, Object?> _create(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final name = args.requiredText('name');
    if (name.length > 60) throw ToolError('name is too long');
    final lib = _libraryUid(args);
    final library = Library.shared;
    if (library.categoriesOf(lib).any((c) => sameValue(c.name, name))) {
      throw ToolError(
        'There is already a category "$name". Use add_category_values.',
      );
    }
    final values = args.texts('values') ?? const [];
    late ScoreCategory made;
    library.batch(() {
      made = library.addCategory(lib, name)!;
      if (args.flag('single')) {
        library.editCategory(lib, made.uid, single: true);
      }
      for (final v in values) {
        library.addCategoryValue(lib, made.uid, v);
      }
    });
    AiStore.shared.report(by, AiActivityKind.categoriesChanged);
    return json(lib, made.uid);
  }

  static Map<String, Object?> _addValues(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final (lib, c) = named(args);
    final library = Library.shared;
    final values = args.texts('values') ?? const [];
    if (values.isEmpty) throw ToolError('values must list at least one');
    library.batch(() {
      for (final v in values) {
        library.addCategoryValue(lib, c.uid, v);
      }
    });
    AiStore.shared.report(by, AiActivityKind.categoriesChanged);
    return json(lib, c.uid);
  }
}
