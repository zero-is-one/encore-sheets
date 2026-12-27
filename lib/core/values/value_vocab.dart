import '../models/score.dart';
import 'value_match.dart';

/// The list fields of a score that values fields edit.
enum ValueKind {
  composers,
  genres,
  tags;

  /// Kept as one text with commas between the values, so none can have a
  /// comma in it.
  bool get commaJoined => this != tags;

  /// [s]'s values for this field.
  List<String> of(Score s) => switch (this) {
    composers => s.composers,
    genres => s.genres,
    tags => s.tags,
  };

  /// [s] with [values] in this field.
  Score put(Score s, List<String> values) => switch (this) {
    composers => s.copyWith(composer: values.join(', ')),
    genres => s.copyWith(era: values.join(', ')),
    tags => s.copyWith(tags: values),
  };

  /// [value] as one value of this field: trimmed, and with no comma where
  /// that would make two of it.
  String clean(String value) =>
      (commaJoined ? value.replaceAll(',', ' ') : value).trim().replaceAll(
        RegExp(r'\s+'),
        ' ',
      );
}

/// Every value of [values] across [scores] with how many scores use it,
/// the most used first. Values differing only in case or accents count
/// as one, spelled as most scores spell it.
Map<String, int> valueVocab(
  Iterable<Score> scores,
  List<String> Function(Score) values,
) {
  final counts = <String, Map<String, int>>{};
  for (final s in scores) {
    final seen = <String>{};
    for (final v in values(s)) {
      final f = foldValue(v);
      if (f.isEmpty || !seen.add(f)) continue;
      final spellings = counts.putIfAbsent(f, () => {});
      spellings[v.trim()] = (spellings[v.trim()] ?? 0) + 1;
    }
  }
  final out = [
    for (final spellings in counts.values)
      (
        spellings.entries.reduce((a, b) => b.value > a.value ? b : a).key,
        spellings.values.fold(0, (a, b) => a + b),
      ),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return {for (final (v, n) in out) v: n};
}

/// Why a value is suggested: it's in the score's name, or [shared] of the
/// [of] other scores by [composer] have it.
typedef ValueHint = ({String value, String? composer, int shared, int of});

/// Values for [kind] that a score probably has, from what the library
/// already knows: values of [vocab] named in [name] (title, file name),
/// and, except for composers, values most other [scores] by the same
/// [composers] share. Leaves out [picked] and the score [exceptId].
List<ValueHint> valueHints({
  required ValueKind kind,
  required Map<String, int> vocab,
  required Iterable<Score> scores,
  String name = '',
  List<String> composers = const [],
  List<String> picked = const [],
  int? exceptId,
  int max = 6,
}) {
  final out = <ValueHint>[];
  bool fresh(String v) =>
      !picked.any((p) => sameValue(p, v)) &&
      !out.any((h) => sameValue(h.value, v));

  final words = _words(name);
  for (final v in vocab.keys) {
    final w = _words(v);
    if (w.join().length < 3 || !_contains(words, w) || !fresh(v)) continue;
    out.add((value: v, composer: null, shared: 0, of: 0));
  }

  if (kind != ValueKind.composers) {
    for (final c in composers) {
      final theirs = [
        for (final s in scores)
          if (s.id != exceptId && s.composers.any((x) => sameValue(x, c))) s,
      ];
      if (theirs.length < 2) continue;
      final shared = valueVocab(theirs, kind.of);
      for (final e in shared.entries) {
        if (e.value < 2 || e.value * 2 < theirs.length || !fresh(e.key)) {
          continue;
        }
        final spelled = vocabSpelling(vocab, e.key) ?? e.key;
        out.add((
          value: spelled,
          composer: c,
          shared: e.value,
          of: theirs.length,
        ));
      }
    }
  }
  return out.take(max).toList();
}

/// [s] as folded words, splitting at anything not a letter or digit.
List<String> _words(String s) => [
  for (final w in foldValue(s).split(_notWord))
    if (w.isNotEmpty) w,
];

final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Whether [words] has [part] as a run of whole words.
bool _contains(List<String> words, List<String> part) {
  if (part.isEmpty) return false;
  for (var i = 0; i + part.length <= words.length; i++) {
    var all = true;
    for (var j = 0; j < part.length && all; j++) {
      all = words[i + j] == part[j];
    }
    if (all) return true;
  }
  return false;
}
