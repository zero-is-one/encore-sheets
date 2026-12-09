import '../../../../core/models/score.dart';
import 'created_filter.dart';
import 'length_filter.dart';

export 'length_filter.dart';

/// The Scores popover's filters. Values within a group widen the match
/// (Baroque or Romantic); groups narrow it (Baroque and Easy). Empty groups
/// don't filter.
class ScoreFilters {
  const ScoreFilters({
    this.genres = const {},
    this.composers = const {},
    this.tags = const {},
    this.difficulties = const {},
    this.minRating = 0,
    this.length,
    this.created,
  });

  static const none = ScoreFilters();

  /// Genres or eras (`Score.era`).
  final Set<String> genres;
  final Set<String> composers;

  /// Matches a score's tags.
  final Set<String> tags;

  /// 1–3 dots.
  final Set<int> difficulties;

  /// At least this many stars (0: any).
  final int minRating;
  final LengthFilter? length;

  /// When the score was added to the library.
  final CreatedFilter? created;

  bool get isEmpty =>
      genres.isEmpty &&
      composers.isEmpty &&
      tags.isEmpty &&
      difficulties.isEmpty &&
      minRating == 0 &&
      length == null &&
      created == null;

  bool matches(Score s, {required DateTime now}) {
    if (genres.isNotEmpty && !genres.contains(s.era)) return false;
    if (composers.isNotEmpty && !composers.contains(s.composer)) return false;
    if (tags.isNotEmpty && !s.tags.any(tags.contains)) return false;
    if (difficulties.isNotEmpty && !difficulties.contains(s.difficulty)) {
      return false;
    }
    if (s.rating < minRating) return false;
    if (length case final band? when !band.contains(s.minutes)) return false;
    if (created case final c? when !c.matches(s.addedAt, now: now)) {
      return false;
    }
    return true;
  }

  ScoreFilters copyWith({
    Set<String>? genres,
    Set<String>? composers,
    Set<String>? tags,
    Set<int>? difficulties,
    int? minRating,
    LengthFilter? length,
    bool clearLength = false,
    CreatedFilter? created,
    bool clearCreated = false,
  }) => ScoreFilters(
    genres: genres ?? this.genres,
    composers: composers ?? this.composers,
    tags: tags ?? this.tags,
    difficulties: difficulties ?? this.difficulties,
    minRating: minRating ?? this.minRating,
    length: clearLength ? null : length ?? this.length,
    created: clearCreated ? null : created ?? this.created,
  );
}

/// [set] with [value] added, or removed if it was there.
Set<T> toggled<T>(Set<T> set, T value) =>
    set.contains(value) ? ({...set}..remove(value)) : {...set, value};
