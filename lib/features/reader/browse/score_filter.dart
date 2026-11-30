import '../../../core/sample_data/sample_library.dart';
import 'browse_models.dart';

/// The library's scores narrowed by the filter [chip] (an era or tag, or
/// "All") and the search [query], in [sort] order.
List<Score> filterScores({
  required String chip,
  required String query,
  required ScoreSort sort,
}) {
  var list = [...sampleScores];
  if (chip != 'All') {
    list = list.where((s) => s.era == chip || s.tags.contains(chip)).toList();
  }
  final q = query.toLowerCase();
  if (q.isNotEmpty) {
    list = list
        .where(
          (s) => [
            s.title,
            s.subtitle,
            s.composer,
            s.era,
            ...s.tags,
          ].join(' ').toLowerCase().contains(q),
        )
        .toList();
  }
  switch (sort) {
    case ScoreSort.title:
      list.sort((a, b) => a.title.compareTo(b.title));
    case ScoreSort.composer:
      list.sort((a, b) => a.composerSurname.compareTo(b.composerSurname));
    case ScoreSort.pages:
      list.sort((a, b) => b.pages.compareTo(a.pages));
    case ScoreSort.recent:
      break;
  }
  return list;
}
