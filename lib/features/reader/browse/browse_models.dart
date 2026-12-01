import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import 'filters/score_filters.dart';

/// Sort order of the Scores popover.
enum ScoreSort {
  recent,
  title,
  composer,
  pages;

  String label(AppLocalizations l10n) => switch (this) {
    recent => l10n.browseSortRecent,
    title => l10n.browseSortTitle,
    composer => l10n.browseSortComposer,
    pages => l10n.browseSortPages,
  };
}

/// How the Scores and Setlists popovers list their items: rows with a
/// cover thumbnail, or single-line rows without one.
enum ListLayout { list, compact }

/// How each library's Scores list was last shown (its filters, sort and
/// layout), kept while the app runs, so going back to a library finds it
/// as it was left.
class ScoreBrowse {
  ScoreFilters filters = ScoreFilters.none;
  ScoreSort sort = ScoreSort.recent;
  ListLayout layout = ListLayout.list;

  /// By library uid, for each [Library] (a new or restored one starts
  /// afresh).
  static final _all = Expando<Map<String, ScoreBrowse>>();

  /// Library [uid]'s ('' for All Libraries).
  static ScoreBrowse of(String uid) =>
      (_all[Library.shared] ??= {}).putIfAbsent(uid, ScoreBrowse.new);
}
