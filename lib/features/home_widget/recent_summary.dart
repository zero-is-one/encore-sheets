import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../links/encore_link.dart';
import '../reader/search/search_parts.dart' show pageLeftOn, progressBarPages;

/// The most scores, and the most setlists, the widget is sent. However big
/// it is, it has no room for more.
const widgetRows = 10;

/// What the home screen widget (Recently played) shows, as JSON: the scores
/// and setlists opened last in the current library, as the reader's search
/// lists them before anything is typed. The widget runs without Flutter, so
/// this holds all its text, in the app's language, and the link each row
/// opens:
///
/// - `scoresHeading`, `setlistsHeading`: over each list.
/// - `scores`: each with its `title`, `sub` (composer and the page it was
///   left on), `short` (the page alone, for a narrow column), `progress`
///   (how far in that page is, in percent; null for a short score) and
///   `link`.
/// - `setlists`: each with its `title`, `sub` (how many scores) and `link`.
///   The one opened last opens where it was left, the others at their first
///   piece.
/// - `message`: shown when both lists are empty, else null.
///
/// [setlistIds] are the setlists opened lately, newest first. Read by
/// RecentSummary.kt on Android and RecentSummary.swift on iPad.
Map<String, Object?> recentSummary(
  Library library,
  AppLocalizations l10n, {
  required List<String> setlistIds,
}) {
  final scores = [
    for (final s
        in library.visibleScores
            .where((s) => s.openedAt != null)
            .take(widgetRows))
      _score(s, l10n),
  ];
  final byId = {for (final l in library.visibleSetlists) l.id: l};
  final setlists = [
    for (final l in <Setlist>{
      ?byId[library.lastSetlistId],
      for (final id in setlistIds) ?byId[id],
    }.take(widgetRows))
      {
        'title': l.name,
        'sub': l10n.commonScoreCount(l.count),
        'link': _setlistLink(library, l),
      },
  ];
  return {
    'scoresHeading': l10n.searchRecentScores,
    'setlistsHeading': l10n.searchRecentSetlists,
    'scores': scores,
    'setlists': setlists,
    'message': scores.isEmpty && setlists.isEmpty
        ? l10n.widgetRecentNone
        : null,
  };
}

Map<String, Object?> _score(Score s, AppLocalizations l10n) {
  final page = pageLeftOn(s);
  final at = page == null ? null : l10n.detailsPageOf(page, s.pages);
  return {
    'title': s.title,
    'sub': [if (s.composer.isNotEmpty) s.composer, ?at].join(' · '),
    'short': at ?? s.composer,
    'progress': page != null && s.pages > progressBarPages
        ? (100 * page / s.pages).round()
        : null,
    'link': '${ScoreLink(s.uid.isEmpty ? '${s.id}' : s.uid).uri}',
  };
}

String _setlistLink(Library library, Setlist l) {
  final entries = l.availableEntries;
  // Nothing in it to open: the list, where it can be edited.
  if (entries.isEmpty) return '${SetlistsLink.uri}';
  final id = l.uid.isEmpty ? l.id : l.uid;
  if (l.id != library.lastSetlistId) return '${SetlistLink(id).uri}';
  // The piece it was left on, or the closest one after it.
  final slot = library.lastPosition - 1;
  final at = entries.firstWhere(
    (e) => e.slot >= slot,
    orElse: () => entries.last,
  );
  return '${SetlistLink(id, piece: at.score.uid, slot: at.slot).uri}';
}
