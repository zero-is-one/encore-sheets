import '../../../core/library/library.dart';
import '../../../core/models/score_category.dart';
import '../../../core/values/value_match.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'category_tools.dart';
import 'tool_kit.dart';

/// Renaming and deleting categories and their values. Scores follow: a
/// renamed value is renamed on them, a deleted one taken off them.
abstract final class CategoryEditTools {
  static final _category = Schema.string('Category name');

  static final all = [
    McpTool(
      name: 'update_category',
      title: 'Update category',
      description:
          'Renames a category, or sets whether a score has one value in it '
          'at most (single: scores with several then keep the first). Needs '
          'a recent backup: see get_backup_status.',
      properties: {
        'category': _category,
        'new_name': Schema.text,
        'single': Schema.flag,
        'library': CategoryTools.library,
        'skip_backup': Schema.skipBackup,
      },
      required: ['category'],
      destructive: true,
      run: _update,
    ),
    McpTool(
      name: 'delete_category',
      title: 'Delete category',
      description:
          'Deletes a category, its values, and every score\'s values in it. '
          'Confirm with the user first. Needs a recent backup: see '
          'get_backup_status.',
      properties: {
        'category': _category,
        'library': CategoryTools.library,
        'skip_backup': Schema.skipBackup,
      },
      required: ['category'],
      destructive: true,
      run: _delete,
    ),
    McpTool(
      name: 'rename_category_value',
      title: 'Rename category value',
      description:
          'Renames a value of a category, on every score that has it. A '
          'name the category already has merges the two. Needs a recent '
          'backup: see get_backup_status.',
      properties: {
        'category': _category,
        'value': Schema.string('The value now'),
        'new_name': Schema.text,
        'library': CategoryTools.library,
        'skip_backup': Schema.skipBackup,
      },
      required: ['category', 'value', 'new_name'],
      destructive: true,
      run: _renameValue,
    ),
    McpTool(
      name: 'delete_category_values',
      title: 'Delete category values',
      description:
          'Deletes values from a category, and from every score that has '
          'them. Needs a recent backup: see get_backup_status.',
      properties: {
        'category': _category,
        'values': Schema.strings,
        'library': CategoryTools.library,
        'skip_backup': Schema.skipBackup,
      },
      required: ['category', 'values'],
      destructive: true,
      run: _deleteValues,
    ),
  ];

  /// [c]'s spelling of [value].
  static String _value(ScoreCategory c, String value) =>
      c.valueLike(value) ??
      (throw ToolError('"${c.name}" has no value "$value"'));

  static Map<String, Object?> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final (lib, c) = CategoryTools.named(args);
    final name = args['new_name'] == null
        ? null
        : args.requiredText('new_name');
    if (name != null) {
      if (name.length > 60) throw ToolError('new_name is too long');
      if (Library.shared
          .categoriesOf(lib)
          .any((x) => x.uid != c.uid && sameValue(x.name, name))) {
        throw ToolError('There is already a category "$name"');
      }
    }
    final single = args['single'] == null ? null : args.flag('single');
    if (name == null && single == null) {
      throw ToolError('Give new_name or single');
    }
    BackupTools.guard(args, by);
    Library.shared.editCategory(lib, c.uid, name: name, single: single);
    AiStore.shared.report(by, AiActivityKind.categoriesChanged);
    return CategoryTools.json(lib, c.uid);
  }

  static Map<String, Object?> _delete(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final (lib, c) = CategoryTools.named(args);
    final scores = Library.shared.categoryCount(lib, c.uid);
    BackupTools.guard(args, by);
    Library.shared.deleteCategory(lib, c.uid);
    AiStore.shared.report(by, AiActivityKind.categoriesChanged);
    return {'deleted': c.name, 'scores_that_had_it': scores};
  }

  static Map<String, Object?> _renameValue(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final (lib, c) = CategoryTools.named(args);
    final value = _value(c, args.requiredText('value'));
    final name = args.requiredText('new_name');
    BackupTools.guard(args, by);
    Library.shared.renameCategoryValue(lib, c.uid, value, name);
    AiStore.shared.report(by, AiActivityKind.categoriesChanged);
    return CategoryTools.json(lib, c.uid);
  }

  static Map<String, Object?> _deleteValues(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final (lib, c) = CategoryTools.named(args);
    final values = {
      for (final v in args.texts('values') ?? const <String>[]) _value(c, v),
    };
    if (values.isEmpty) throw ToolError('values must list at least one');
    BackupTools.guard(args, by);
    Library.shared.batch(() {
      for (final v in values) {
        Library.shared.deleteCategoryValue(lib, c.uid, v);
      }
    });
    AiStore.shared.report(by, AiActivityKind.categoriesChanged);
    return CategoryTools.json(lib, c.uid);
  }
}
