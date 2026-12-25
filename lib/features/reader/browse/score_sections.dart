import '../../../core/sample_data/sample_library.dart';
import 'browse_models.dart';
import 'index_collation.dart';

export 'index_collation.dart'
    show
        compareIndexed,
        indexLanguage,
        indexLetter,
        letterOrder,
        railLetters,
        sortKey;

/// The index rail's letters with no scores in other scripts: `#`, the
/// app language's alphabet, then A–Z ([railLetters]).
List<String> get indexLetters => railLetters(const []);

/// A run of scores under one sticky header: a letter (title sort) or a
/// composer (composer sort), filed under rail [letter].
class ScoreSection {
  ScoreSection({
    required this.label,
    required this.letter,
    required this.scores,
  });

  final String label;
  final String letter;
  final List<Score> scores;
}

/// [scores], already in [sort] order, grouped for the index: by the
/// title's letter in title sort, by composer in composer sort (spellings
/// that sort alike, "Dvořák" and "Dvorak", under the first one's). Null
/// for sorts without an index.
List<ScoreSection>? scoreSections(List<Score> scores, ScoreSort sort) {
  final String Function(Score) labelOf;
  final String Function(Score) letterOf;
  var same = (String a, String b) => a == b;
  switch (sort) {
    case ScoreSort.title:
      labelOf = (s) => indexLetter(s.title);
      letterOf = labelOf;
    case ScoreSort.composer:
      labelOf = (s) => s.composer;
      letterOf = (s) => indexLetter(s.composerSurname);
      same = (a, b) => a == b || sortKey(a) == sortKey(b);
    case ScoreSort.played ||
        ScoreSort.added ||
        ScoreSort.edited ||
        ScoreSort.rating ||
        ScoreSort.difficulty ||
        ScoreSort.key:
      return null;
  }
  final sections = <ScoreSection>[];
  for (final s in scores) {
    final label = labelOf(s);
    if (sections.isNotEmpty && same(sections.last.label, label)) {
      sections.last.scores.add(s);
    } else {
      sections.add(
        ScoreSection(label: label, letter: letterOf(s), scores: [s]),
      );
    }
  }
  return sections;
}

/// The section to jump to for rail [letter]: its first section, else the
/// first one after it in list order, else the last. With [ascending]
/// false the list (and rail) run Z to A.
int sectionForLetter(
  List<ScoreSection> sections,
  String letter, {
  bool ascending = true,
}) {
  final target = letterOrder(letter);
  final i = sections.indexWhere((s) {
    final at = letterOrder(s.letter);
    return ascending ? at >= target : at <= target;
  });
  return i == -1 ? sections.length - 1 : i;
}
