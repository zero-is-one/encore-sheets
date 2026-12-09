import '../../../../core/models/score.dart';
import 'created_filter.dart';
import 'length_filter.dart';

export 'length_filter.dart';

/// Yes/no filters on a score's state.
enum ScoreStatus { annotated, notPlayedRecently, neverOpened }

/// How long since a score was opened before Not played recently matches it.
const notPlayedFor = Duration(days: 30);

/// The Scores popover's filters. Values within a group widen the match
/// (Baroque or Romantic); groups narrow it (Baroque and Easy). Each status
/// must hold. Empty groups don't filter.
class ScoreFilters {
  const ScoreFilters({
    this.genres = const {},
    this.composers = const {},
    this.tags = const {},
    this.grouped = const {},
    this.difficulties = const {},
    this.minRating = 0,
    this.length,
    this.status = const {},
    this.created,
  });

  static const none = ScoreFilters();

  /// Genres or eras (`Score.era`).
  final Set<String> genres;
  final Set<String> composers;

  /// Matches a score's tags (those in no tag group).
  final Set<String> tags;

  /// Tags picked in each tag group's section, by group uid: each group
  /// narrows the match like a filter of its own.
  final Map<String, Set<String>> grouped;

  /// 1–3 dots.
  final Set<int> difficulties;

  /// At least this many stars (0: any).
  final int minRating;
  final LengthFilter? length;
  final Set<ScoreStatus> status;

  /// When the score was added to the library.
  final CreatedFilter? created;

  bool get isEmpty =>
      genres.isEmpty &&
      composers.isEmpty &&
      tags.isEmpty &&
      grouped.values.every((g) => g.isEmpty) &&
      difficulties.isEmpty &&
      minRating == 0 &&
      length == null &&
      status.isEmpty &&
      created == null;

  bool matches(Score s, {required DateTime now}) {
    if (genres.isNotEmpty && !genres.contains(s.era)) return false;
    if (composers.isNotEmpty && !composers.contains(s.composer)) return false;
    if (tags.isNotEmpty && !s.tags.any(tags.contains)) return false;
    for (final g in grouped.values) {
      if (g.isNotEmpty && !s.tags.any(g.contains)) return false;
    }
    if (difficulties.isNotEmpty && !difficulties.contains(s.difficulty)) {
      return false;
    }
    if (s.rating < minRating) return false;
    if (length case final band? when !band.contains(s.minutes)) return false;
    if (created case final c? when !c.matches(s.addedAt, now: now)) {
      return false;
    }
    for (final st in status) {
      final ok = switch (st) {
        ScoreStatus.annotated => s.annotated,
        ScoreStatus.notPlayedRecently =>
          s.openedAt == null || now.difference(s.openedAt!) > notPlayedFor,
        ScoreStatus.neverOpened => s.openedAt == null,
      };
      if (!ok) return false;
    }
    return true;
  }

  ScoreFilters copyWith({
    Set<String>? genres,
    Set<String>? composers,
    Set<String>? tags,
    Map<String, Set<String>>? grouped,
    Set<int>? difficulties,
    int? minRating,
    LengthFilter? length,
    bool clearLength = false,
    Set<ScoreStatus>? status,
    CreatedFilter? created,
    bool clearCreated = false,
  }) => ScoreFilters(
    genres: genres ?? this.genres,
    composers: composers ?? this.composers,
    tags: tags ?? this.tags,
    grouped: grouped ?? this.grouped,
    difficulties: difficulties ?? this.difficulties,
    minRating: minRating ?? this.minRating,
    length: clearLength ? null : length ?? this.length,
    status: status ?? this.status,
    created: clearCreated ? null : created ?? this.created,
  );
}

/// [filters] with [tag] picked, or no longer picked, in tag group
/// [groupUid]'s section.
ScoreFilters toggledInGroup(
  ScoreFilters filters,
  String groupUid,
  String tag,
) => filters.copyWith(
  grouped: {
    ...filters.grouped,
    groupUid: toggled(filters.grouped[groupUid] ?? const {}, tag),
  },
);

/// [set] with [value] added, or removed if it was there.
Set<T> toggled<T>(Set<T> set, T value) =>
    set.contains(value) ? ({...set}..remove(value)) : {...set, value};
