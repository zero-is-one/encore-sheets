import '../../../core/sample_data/sample_library.dart';
import '../../../core/values/value_match.dart';
import '../settings/general_settings.dart';
import 'browse_models.dart';
import 'filters/score_filters.dart';
import 'score_sections.dart';
import 'score_sort.dart';

/// The library's scores narrowed by [filters] and the search [query] (each
/// of its words, in any order, ignoring case and accents), in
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
  Iterable<Score> matches = from ?? Library.shared.visibleScores;
  if (!filters.isEmpty) {
    final at = now ?? DateTime.now();
    matches = matches.where((s) => filters.matches(s, now: at));
  }
  final words = searchWords(query);
  if (words.isNotEmpty) {
    matches = matches.where((s) => matchesWords(s, words));
  }
  final list = matches.toList();
  sortScores(list, sort, ascending: ascending);
  return list;
}

/// A list's scores and index sections ([filterScores], [scoreSections]),
/// kept until what they're made from changes: the library, the search,
/// the filters, the sort, the search fields or the language. A list builds
/// again for much else (a checkbox, a menu, a drag) that leaves it as it
/// was.
class FilteredScores {
  Object? _key;
  ({List<Score> scores, List<ScoreSection>? sections})? _value;

  /// The scores for these, from [from] (the library's visible scores, by
  /// default), worked out again only when one of them changed. [extra]
  /// stands for anything else [from] depends on.
  ({List<Score> scores, List<ScoreSection>? sections}) of({
    required String query,
    required ScoreFilters filters,
    required ScoreSort sort,
    required bool ascending,
    List<Score> Function()? from,
    Object? extra,
  }) {
    final library = Library.shared;
    final key = (
      library,
      library.revision,
      query,
      filters,
      sort,
      ascending,
      searchFieldsKey(),
      indexLanguage,
      extra,
    );
    if (_value case final kept? when key == _key) return kept;
    final scores = filterScores(
      filters: filters,
      query: query,
      sort: sort,
      ascending: ascending,
      from: from?.call(),
    );
    _key = key;
    return _value = (scores: scores, sections: scoreSections(scores, sort));
  }

  /// Works it out afresh next time.
  void clear() => _value = null;
}

/// The fields chosen in Settings › Search, as one number.
int searchFieldsKey() {
  var key = 0;
  for (final f in GeneralSettings.shared.searchIn) {
    key |= 1 << f.index;
  }
  return key;
}

/// What the search matches in [s], folded ([foldValue]: case and accents
/// ignored): the fields chosen in Settings › Search.
///
/// Kept per score (a changed score is a new [Score]), so typing into a
/// search over a big library doesn't fold every score again.
String searchText(Score s) {
  final f = GeneralSettings.shared.searchIn;
  final fields = searchFieldsKey();
  final kept = _searchTexts[s];
  if (kept != null && kept.fields == fields) return kept.text;
  final text = [
    if (f.contains(SearchField.title)) s.title,
    if (f.contains(SearchField.composer)) s.composer,
    if (f.contains(SearchField.genre)) s.era,
    if (f.contains(SearchField.tags)) ...[
      ...s.tags,
      for (final vs in s.categories.values) ...vs,
    ],
  ].map(foldValue).join(' ');
  _searchTexts[s] = (fields: fields, text: text);
  return text;
}

/// The words of search [query], folded like [searchText].
List<String> searchWords(String query) => [
  for (final w in foldValue(query).split(RegExp(r'\s+')))
    if (w.isNotEmpty) w,
];

/// Every one of [words] must be in [s], in any order: "bach prelude" finds
/// "Prelude in C — J.S. Bach".
bool matchesWords(Score s, List<String> words) {
  final text = searchText(s);
  return words.every(text.contains);
}

/// [s]'s title, folded ([foldValue]), kept per score like [searchText].
String foldedTitle(Score s) => _titles[s] ??= foldValue(s.title);

final _titles = Expando<String>();

final _searchTexts = Expando<({int fields, String text})>();
