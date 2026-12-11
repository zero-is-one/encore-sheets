import '../../../core/sample_data/sample_library.dart';
import '../../../core/values/value_match.dart';
import '../settings/general_settings.dart';
import 'browse_models.dart';
import 'filters/score_filters.dart';
import 'score_sort.dart';

/// The library's scores narrowed by [filters] and the search [query], in
/// [sort] order (flipped unless [ascending], see [sortScores]). [from]
/// replaces the library (e.g. with in-memory edits applied); [now] is for
/// the time-based filters.
List<Score> filterScores({
  required String query,
  required ScoreSort sort,
  bool ascending = true,
  ScoreFilters filters = ScoreFilters.none,
  List<Score>? from,
  DateTime? now,
}) {
  var list = [...from ?? Library.shared.visibleScores];
  if (!filters.isEmpty) {
    final at = now ?? DateTime.now();
    list = list.where((s) => filters.matches(s, now: at)).toList();
  }
  final q = foldValue(query);
  if (q.isNotEmpty) {
    list = list.where((s) => searchText(s).contains(q)).toList();
  }
  sortScores(list, sort, ascending: ascending);
  return list;
}

/// What the search matches in [s], folded ([foldValue]: case and accents
/// ignored): the fields chosen in Settings › Search.
String searchText(Score s) {
  final f = GeneralSettings.shared.searchIn;
  return [
    if (f.contains(SearchField.title)) s.title,
    if (f.contains(SearchField.composer)) s.composer,
    if (f.contains(SearchField.genre)) s.era,
    if (f.contains(SearchField.tags)) ...[
      ...s.tags,
      for (final vs in s.categories.values) ...vs,
    ],
  ].map(foldValue).join(' ');
}
