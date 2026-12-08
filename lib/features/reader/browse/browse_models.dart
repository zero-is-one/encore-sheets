import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import 'filters/score_filters.dart';

/// Sort order of the Scores popover.
enum ScoreSort {
  title,
  composer,
  added,
  edited,
  rating,
  difficulty,
  key;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.browseSortTitle,
    composer => l10n.browseSortComposer,
    added => l10n.browseSortAdded,
    edited => l10n.browseSortEdited,
    rating => l10n.browseSortRating,
    difficulty => l10n.browseSortDifficulty,
    key => l10n.browseSortKey,
  };

  /// The direction picking this sort starts in: A to Z, easiest first and
  /// C to B; dates newest first and ratings most stars first.
  bool get startsAscending => !{added, edited, rating}.contains(this);
}

/// Sort order of the Setlists popover; [SetlistBrowse.ascending] flips it.
enum SetlistSort {
  name,
  played,
  added,
  edited,
  folder;

  String label(AppLocalizations l10n) => switch (this) {
    name => l10n.browseSortName,
    played => l10n.browseSortPlayed,
    added => l10n.browseSortAdded,
    edited => l10n.browseSortEdited,
    folder => l10n.browseSortFolder,
  };

  /// The direction picking this sort starts in: A to Z for names and
  /// folders, newest first for dates.
  bool get startsAscending => this == name || this == folder;
}

/// How each library's Scores list was last shown (its filters and sort),
/// kept while the app runs, so going back to a library finds it as it was
/// left.
class ScoreBrowse {
  ScoreFilters filters = ScoreFilters.none;
  ScoreSort sort = ScoreSort.title;

  /// See [sortScores]: false flips [sort].
  bool ascending = true;

  /// Picks [s], starting in its own direction.
  void sortBy(ScoreSort s) {
    sort = s;
    ascending = s.startsAscending;
  }

  /// By library uid, for each [Library] (a new or restored one starts
  /// afresh).
  static final _all = Expando<Map<String, ScoreBrowse>>();

  /// Library [uid]'s ('' for All Libraries).
  static ScoreBrowse of(String uid) =>
      (_all[Library.shared] ??= {}).putIfAbsent(uid, ScoreBrowse.new);
}

/// How the Setlists list was last sorted, kept while the app runs.
class SetlistBrowse {
  SetlistSort sort = SetlistSort.name;

  /// A to Z, oldest first; false: Z to A, newest first.
  bool ascending = true;

  /// Picks [s], starting in its own direction.
  void sortBy(SetlistSort s) {
    sort = s;
    ascending = s.startsAscending;
  }

  static final _all = Expando<SetlistBrowse>();

  /// The current [Library]'s (a new or restored one starts afresh).
  static SetlistBrowse get shared => _all[Library.shared] ??= SetlistBrowse();
}
