import '../../../../core/models/score.dart';
import 'created_filter.dart';

/// Yes/no filters on a score's state.
enum ScoreStatus { favorite, annotated, notPlayedRecently, neverOpened }

/// Performance length bands of the Length filter.
enum LengthBand {
  upTo3(0, 3),
  upTo5(0, 5),
  upTo10(0, 10),
  over10(10, null),
  upTo30(0, 30),
  upTo60(0, 60),
  over60(60, null);

  const LengthBand(this.minMinutes, this.maxMinutes);

  /// Longer than this many minutes (0: no lower bound).
  final int minMinutes;

  /// At most this many minutes (null: no upper bound).
  final int? maxMinutes;

  bool contains(int minutes) =>
      (minMinutes == 0 || minutes > minMinutes) &&
      (maxMinutes == null || minutes <= maxMinutes!);
}

/// The Length bands offered for scores (setlists run longer).
const scoreLengthBands = [
  LengthBand.upTo3,
  LengthBand.upTo5,
  LengthBand.upTo10,
  LengthBand.over10,
];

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

  /// Matches a score's tags or labels.
  final Set<String> tags;

  /// 1–3 dots.
  final Set<int> difficulties;

  /// At least this many stars (0: any).
  final int minRating;
  final LengthBand? length;
  final Set<ScoreStatus> status;

  /// When the score was added to the library.
  final CreatedFilter? created;

  bool get isEmpty =>
      genres.isEmpty &&
      composers.isEmpty &&
      tags.isEmpty &&
      difficulties.isEmpty &&
      minRating == 0 &&
      length == null &&
      status.isEmpty &&
      created == null;

  bool matches(Score s, {required DateTime now}) {
    if (genres.isNotEmpty && !genres.contains(s.era)) return false;
    if (composers.isNotEmpty && !composers.contains(s.composer)) return false;
    if (tags.isNotEmpty &&
        !s.tags.any(tags.contains) &&
        !s.labels.any(tags.contains)) {
      return false;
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
        ScoreStatus.favorite => s.favorite,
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
    Set<int>? difficulties,
    int? minRating,
    LengthBand? length,
    bool clearLength = false,
    Set<ScoreStatus>? status,
    CreatedFilter? created,
    bool clearCreated = false,
  }) => ScoreFilters(
    genres: genres ?? this.genres,
    composers: composers ?? this.composers,
    tags: tags ?? this.tags,
    difficulties: difficulties ?? this.difficulties,
    minRating: minRating ?? this.minRating,
    length: clearLength ? null : length ?? this.length,
    status: status ?? this.status,
    created: clearCreated ? null : created ?? this.created,
  );
}

/// [set] with [value] added, or removed if it was there.
Set<T> toggled<T>(Set<T> set, T value) =>
    set.contains(value) ? ({...set}..remove(value)) : {...set, value};
