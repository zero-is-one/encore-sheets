import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_category.dart';
import '../../../core/values/value_match.dart';
import '../../reader/marks/bookmark_items.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

/// Changing scores' details: title, composer, genre, key, tags, rating,
/// difficulty, length and category values, for many scores at once. All
/// of a call is checked before any of it is saved, and it waits for a
/// backup ([BackupTools.guard]).
abstract final class ScoreEditTools {
  static const maxScores = 500;

  static final all = [
    McpTool(
      name: 'update_scores',
      title: 'Update scores',
      description:
          'Changes details of one or more scores. Give only the fields to '
          'change. tags replaces all tags; add_tags and remove_tags change '
          'some. categories sets a category\'s values by its name '
          '(list_categories): an empty list clears it, a new value is '
          'added to the category. Needs a recent backup: see '
          'get_backup_status.',
      properties: {
        'changes': {
          'type': 'array',
          'maxItems': maxScores,
          'items': {
            'type': 'object',
            'properties': {
              'id': Schema.scoreId,
              'title': Schema.text,
              'composer': Schema.text,
              'genre': Schema.text,
              'key': Schema.text,
              'rating': Schema.integer('0 clears it', min: 0, max: 5),
              'difficulty': Schema.integer('0 clears it', min: 0, max: 5),
              'length_seconds': Schema.integer(
                'Performance length; 0 clears it',
                min: 0,
              ),
              'tags': Schema.strings,
              'add_tags': Schema.strings,
              'remove_tags': Schema.strings,
              'categories': {
                'type': 'object',
                'additionalProperties': Schema.strings,
              },
            },
            'required': ['id'],
          },
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['changes'],
      destructive: true,
      run: _update,
    ),
  ];

  static Map<String, Object?> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final raw = args['changes'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('changes must list at least one score');
    }
    if (raw.length > maxScores) throw ToolError('At most $maxScores scores');
    // Check everything first: a mistake anywhere saves nothing.
    final edits = <(Score, Map<String, Object?>)>[];
    for (final (i, c) in raw.indexed) {
      if (c is! Map) throw ToolError('changes[$i] must be an object');
      final change = c.cast<String, Object?>();
      try {
        final s = change.score('id');
        _apply(s, change, check: true);
        edits.add((s, change));
      } on ToolError catch (e) {
        throw ToolError('changes[$i]: ${e.message}');
      }
    }
    BackupTools.guard(args, by);
    final library = Library.shared;
    final changed = <int>{};
    library.batch(() {
      for (final (s, change) in edits) {
        // As it is now: a change before this one may be to the same score.
        final after = _apply(library.byId(s.id), change);
        if (after == null) continue;
        library.update(after);
        // A piece and the bookmark it was made from keep the same name.
        if (after.isItem) renameItemBookmark(after, after.title);
        changed.add(s.id);
      }
    });
    if (changed.isNotEmpty) {
      AiStore.shared.report(
        by,
        AiActivityKind.scoresChanged,
        count: changed.length,
      );
    }
    return {
      'changed': changed.length,
      'scores': [for (final id in changed) scoreJson(library.byId(id))],
    };
  }

  /// [s] with [c] applied, or null when nothing changes. With [check],
  /// only finds mistakes: adds no category values.
  static Score? _apply(Score s, Map<String, Object?> c, {bool check = false}) {
    var out = s;
    String? field(String key) => c.text(key);
    if (field('title') case final t? when t.isNotEmpty) {
      out = out.copyWith(title: t);
    }
    if (field('composer') case final v?) out = out.copyWith(composer: v);
    if (field('genre') case final v?) out = out.copyWith(era: v);
    if (field('key') case final v?) out = out.copyWith(keySignature: v);
    if (c.integer('rating', min: 0, max: 5) case final v?) {
      out = out.copyWith(rating: v);
    }
    if (c.integer('difficulty', min: 0, max: 5) case final v?) {
      out = out.copyWith(difficulty: v);
    }
    if (c.integer('length_seconds', min: 0, max: 24 * 3600) case final v?) {
      out = v == 0
          ? out.copyWith(clearSeconds: true)
          : out.copyWith(seconds: v);
    }
    var tags = c.texts('tags') ?? out.tags;
    final add = c.texts('add_tags') ?? const [];
    final remove = c.texts('remove_tags') ?? const [];
    tags = [
      for (final t in tags)
        if (!remove.any((r) => sameValue(r, t))) t,
    ];
    for (final t in add) {
      if (!tags.any((x) => sameValue(x, t))) tags.add(t);
    }
    if (!_same(tags, out.tags)) out = out.copyWith(tags: tags);
    final cats = c['categories'];
    if (cats != null) {
      if (cats is! Map) throw ToolError('categories must be an object');
      for (final MapEntry(:key, :value) in cats.entries) {
        final values = {'v': value}.texts('v') ?? const [];
        final (lib, cat) = _category(s, '$key');
        if (cat.single && values.length > 1) {
          throw ToolError('Category "${cat.name}" takes one value');
        }
        if (check) continue;
        final spelled = [
          for (final v in values)
            Library.shared.addCategoryValue(lib, cat.uid, v) ?? v,
        ];
        out = out.withCategory(cat.uid, spelled);
      }
    }
    return _sameScore(s, out) ? null : out;
  }

  /// The category named [name] in one of [s]'s libraries, and that
  /// library's uid.
  static (String, ScoreCategory) _category(Score s, String name) {
    final library = Library.shared;
    for (final l in library.libraries) {
      if (!library.hasOneLibrary && !library.showsIn(s, l.uid)) continue;
      for (final c in l.categories) {
        if (sameValue(c.name, name)) return (l.uid, c);
      }
    }
    throw ToolError('No category "$name" for this score. Use list_categories.');
  }

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length && a.indexed.every((e) => e.$2 == b[e.$1]);

  static bool _sameScore(Score a, Score b) =>
      a.title == b.title &&
      a.composer == b.composer &&
      a.era == b.era &&
      a.keySignature == b.keySignature &&
      a.rating == b.rating &&
      a.difficulty == b.difficulty &&
      a.seconds == b.seconds &&
      _same(a.tags, b.tags) &&
      a.categories.length == b.categories.length &&
      a.categories.entries.every(
        (e) => _same(e.value, b.categories[e.key] ?? const []),
      );
}
