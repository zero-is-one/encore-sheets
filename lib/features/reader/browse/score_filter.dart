import '../../../core/sample_data/sample_library.dart';
import '../settings/general_settings.dart';
import 'browse_models.dart';
import 'score_sections.dart';

/// The library's scores narrowed by the filter [chip] (an era or tag, or
/// "All") and the search [query], in [sort] order. [from] replaces the
/// library (e.g. with in-memory edits applied).
List<Score> filterScores({
  required String chip,
  required String query,
  required ScoreSort sort,
  List<Score>? from,
}) {
  var list = [...from ?? Library.shared.scores];
  if (chip != 'All') {
    list = list.where((s) => s.era == chip || s.tags.contains(chip)).toList();
  }
  final q = query.toLowerCase();
  if (q.isNotEmpty) {
    list = list.where((s) => searchText(s).contains(q)).toList();
  }
  switch (sort) {
    case ScoreSort.title:
      list.sort((a, b) => compareIndexed(a.title, b.title));
    case ScoreSort.composer:
      // Surname first; composer then title keep each composer's scores
      // together and in order.
      list.sort((a, b) {
        final bySurname = compareIndexed(a.composerSurname, b.composerSurname);
        if (bySurname != 0) return bySurname;
        final byComposer = sortKey(a.composer).compareTo(sortKey(b.composer));
        return byComposer != 0 ? byComposer : compareIndexed(a.title, b.title);
      });
    case ScoreSort.pages:
      list.sort((a, b) => b.pages.compareTo(a.pages));
    case ScoreSort.recent:
      break;
  }
  return list;
}

/// What the search matches in [s], lower-cased: the fields chosen in
/// Settings › Search.
String searchText(Score s) {
  final f = GeneralSettings.shared.searchIn;
  return [
    if (f.contains(SearchField.title)) s.title,
    if (f.contains(SearchField.reference)) s.subtitle,
    if (f.contains(SearchField.composer)) s.composer,
    if (f.contains(SearchField.genre)) s.era,
    if (f.contains(SearchField.tags)) ...s.tags,
    if (f.contains(SearchField.labels)) ...s.labels,
  ].join(' ').toLowerCase();
}
