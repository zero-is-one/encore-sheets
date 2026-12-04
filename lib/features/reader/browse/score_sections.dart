import '../../../core/sample_data/sample_library.dart';
import 'browse_models.dart';

/// The index rail's letters, in list order: `#` (digits and symbols), then
/// A–Z.
final indexLetters = [
  '#',
  for (var c = 0x41; c <= 0x5A; c++) String.fromCharCode(c),
];

const _accents = {
  'a': 'àáâãäåā',
  'c': 'çč',
  'e': 'èéêëē',
  'i': 'ìíîïī',
  'n': 'ñ',
  'o': 'òóôõöøō',
  's': 'š',
  'u': 'ùúûüū',
  'y': 'ýÿ',
  'z': 'ž',
};

final _fold = {
  for (final e in _accents.entries)
    for (final ch in e.value.split('')) ch: e.key,
};

/// [text] lowercased with common accents removed, for sorting.
String sortKey(String text) =>
    text.trimLeft().toLowerCase().split('').map((c) => _fold[c] ?? c).join();

/// The index letter [text] files under: its first letter (accents
/// ignored), or `#` when it starts with anything else.
String indexLetter(String text) {
  final key = sortKey(text);
  if (key.isEmpty) return '#';
  final c = key.codeUnitAt(0);
  return c >= 0x61 && c <= 0x7A ? String.fromCharCode(c - 0x20) : '#';
}

/// Index order: by [indexLetter] (so `#` comes first), then by [sortKey].
int compareIndexed(String a, String b) {
  final byLetter = indexLetters
      .indexOf(indexLetter(a))
      .compareTo(indexLetters.indexOf(indexLetter(b)));
  return byLetter != 0 ? byLetter : sortKey(a).compareTo(sortKey(b));
}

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
/// title's letter in title sort, by composer in composer sort. Null for
/// sorts without an index.
List<ScoreSection>? scoreSections(List<Score> scores, ScoreSort sort) {
  final String Function(Score) labelOf;
  final String Function(Score) letterOf;
  switch (sort) {
    case ScoreSort.title:
      labelOf = (s) => indexLetter(s.title);
      letterOf = labelOf;
    case ScoreSort.composer:
      labelOf = (s) => s.composer;
      letterOf = (s) => indexLetter(s.composerSurname);
    case ScoreSort.added ||
        ScoreSort.edited ||
        ScoreSort.rating ||
        ScoreSort.difficulty ||
        ScoreSort.key:
      return null;
  }
  final sections = <ScoreSection>[];
  for (final s in scores) {
    final label = labelOf(s);
    if (sections.isNotEmpty && sections.last.label == label) {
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
  final target = indexLetters.indexOf(letter);
  final i = sections.indexWhere((s) {
    final at = indexLetters.indexOf(s.letter);
    return ascending ? at >= target : at <= target;
  });
  return i == -1 ? sections.length - 1 : i;
}
