import '../../../../core/sample_data/sample_library.dart';
import '../../../../core/values/value_match.dart';
import 'created_filter.dart';
import 'missing_filter.dart';
import 'pages_filter.dart';

export 'missing_filter.dart' show MissingDetail;
export 'pages_filter.dart';

/// The Scores popover's filters. Values within a group widen the match
/// (Baroque or Romantic); groups narrow it (Baroque and Easy). Empty groups
/// don't filter.
class ScoreFilters {
  const ScoreFilters({
    this.genres = const {},
    this.composers = const {},
    this.tags = const {},
    this.categories = const {},
    this.difficulties = const {},
    this.minRating = 0,
    this.pages,
    this.created,
    this.missing = const {},
    this.justAdded,
  });

  static const none = ScoreFilters();

  /// Genres or eras: matches any of a score's (`Score.genres`), like
  /// [composers].
  final Set<String> genres;
  final Set<String> composers;

  /// Matches a score's tags.
  final Set<String> tags;

  /// Values picked in each category's section, by category uid: each
  /// category narrows the match like a filter of its own.
  final Map<String, Set<String>> categories;

  /// 1–3 dots.
  final Set<int> difficulties;

  /// At least this many stars (0: any).
  final int minRating;
  final PagesFilter? pages;

  /// When the score was added to the library.
  final CreatedFilter? created;

  /// Without any of these details.
  final Set<MissingDetail> missing;

  /// Ids of the scores the last import added ("Show them" on its message).
  final Set<int>? justAdded;

  bool get isEmpty =>
      genres.isEmpty &&
      composers.isEmpty &&
      tags.isEmpty &&
      categories.values.every((c) => c.isEmpty) &&
      difficulties.isEmpty &&
      minRating == 0 &&
      pages == null &&
      created == null &&
      missing.isEmpty &&
      justAdded == null;

  bool matches(Score s, {required DateTime now}) {
    if (genres.isNotEmpty && !s.genres.any(genres.contains)) return false;
    if (composers.isNotEmpty && !s.composers.any(composers.contains)) {
      return false;
    }
    if (tags.isNotEmpty && !s.tags.any(tags.contains)) return false;
    for (final MapEntry(key: uid, value: picked) in categories.entries) {
      if (picked.isNotEmpty &&
          !Library.shared
              .categoryValuesOf(s, uid)
              // Another library may spell it differently.
              .any((v) => picked.any((p) => sameValue(p, v)))) {
        return false;
      }
    }
    if (difficulties.isNotEmpty && !difficulties.contains(s.difficulty)) {
      return false;
    }
    if (s.rating < minRating) return false;
    if (pages case final band? when !band.contains(s.pages)) return false;
    if (created case final c? when !c.matches(s.addedAt, now: now)) {
      return false;
    }
    if (missing.isNotEmpty && !missing.any((d) => d.isMissing(s))) return false;
    if (justAdded case final ids? when !ids.contains(s.id)) return false;
    return true;
  }

  ScoreFilters copyWith({
    Set<String>? genres,
    Set<String>? composers,
    Set<String>? tags,
    Map<String, Set<String>>? categories,
    Set<int>? difficulties,
    int? minRating,
    PagesFilter? pages,
    bool clearPages = false,
    CreatedFilter? created,
    bool clearCreated = false,
    Set<MissingDetail>? missing,
    bool clearJustAdded = false,
  }) => ScoreFilters(
    genres: genres ?? this.genres,
    composers: composers ?? this.composers,
    tags: tags ?? this.tags,
    categories: categories ?? this.categories,
    difficulties: difficulties ?? this.difficulties,
    minRating: minRating ?? this.minRating,
    pages: clearPages ? null : pages ?? this.pages,
    created: clearCreated ? null : created ?? this.created,
    missing: missing ?? this.missing,
    justAdded: clearJustAdded ? null : justAdded,
  );
}

/// [filters] with [value] picked, or no longer picked, in category
/// [uid]'s section.
ScoreFilters toggledInCategory(
  ScoreFilters filters,
  String uid,
  String value,
) => filters.copyWith(
  categories: {
    ...filters.categories,
    uid: toggled(filters.categories[uid] ?? const {}, value),
  },
);

/// [set] with [value] added, or removed if it was there.
Set<T> toggled<T>(Set<T> set, T value) =>
    set.contains(value) ? ({...set}..remove(value)) : {...set, value};
