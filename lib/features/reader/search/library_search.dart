import '../../../core/sample_data/sample_library.dart';
import '../browse/score_filter.dart';

/// What the reader's search popover lists for [query]: past searches,
/// scores and setlists. With no query it's every past search, the most
/// recently opened scores and every setlist (the one being played first).
typedef LibrarySearch = ({
  List<String> recent,
  List<Score> scores,
  List<Setlist> setlists,
});

/// Scores listed with no query.
const recentScoreCount = 8;

LibrarySearch searchLibrary(String query, {required List<String> recent}) {
  final q = query.trim().toLowerCase();
  final library = Library.shared;
  if (q.isEmpty) {
    final setlists = [...library.visibleSetlists]
      ..sort((a, b) => (b.active ? 1 : 0) - (a.active ? 1 : 0));
    return (
      recent: recent,
      // The library keeps scores most recently opened first.
      scores: [...library.visibleScores.take(recentScoreCount)],
      setlists: setlists,
    );
  }
  return (
    recent: [
      for (final r in recent)
        if (r.toLowerCase().contains(q) && r.toLowerCase() != q) r,
    ],
    // The fields Settings › Search picks, as in the Scores popover.
    scores: [
      for (final s in library.visibleScores)
        if (searchText(s).contains(q)) s,
    ],
    setlists: [
      for (final l in library.visibleSetlists)
        if ('${l.name} ${l.meta}'.toLowerCase().contains(q)) l,
    ],
  );
}
