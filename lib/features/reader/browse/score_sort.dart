import '../../../core/library/last_played.dart';
import '../../../core/sample_data/sample_library.dart';
import 'browse_models.dart';
import 'score_sections.dart';

/// Sorts [list] in place in [sort] order: [ascending] is A to Z, oldest
/// first, fewest stars, easiest, C to B; false flips it. Scores missing the
/// sorted value (no date, rating, difficulty or key) go last either way, but
/// never played counts as played longest ago: last with the newest first,
/// first when flipped. Ties go by title, A to Z.
void sortScores(List<Score> list, ScoreSort sort, {bool ascending = true}) {
  final language = indexLanguage;
  if (language != _collationFor || _collation.length > 50000) {
    _collation.clear();
    _collationFor = language;
  }
  (int, String) keyOf(String t) =>
      _collation[t] ??= (letterOrder(indexLetter(t)), sortKey(t));
  int compareText(String a, String b) {
    final (x, y) = (keyOf(a), keyOf(b));
    return x.$1 != y.$1 ? x.$1 - y.$1 : x.$2.compareTo(y.$2);
  }

  int byTitle(Score a, Score b) => compareText(a.title, b.title);
  DateTime? edited(Score s) => s.updatedAt ?? s.addedAt;

  // How far back a score goes for lacking the value (0: has it, 2: none;
  // 1: a key that isn't one, still compared), and how
  // two scores that have it compare, ascending.
  final (
    int Function(Score) tier,
    int Function(Score, Score) compare,
  ) = switch (sort) {
    ScoreSort.title => ((_) => 0, byTitle),
    // Surname first; composer keeps each composer's scores together.
    ScoreSort.composer => (
      (_) => 0,
      (a, b) {
        final by = compareText(a.composerSurname, b.composerSurname);
        return by != 0
            ? by
            : keyOf(a.composer).$2.compareTo(keyOf(b.composer).$2);
      },
    ),
    ScoreSort.played => ((_) => 0, _byPlayed(list)),
    ScoreSort.added => (
      (s) => s.addedAt == null ? 2 : 0,
      (a, b) => a.addedAt!.compareTo(b.addedAt!),
    ),
    ScoreSort.edited => (
      (s) => edited(s) == null ? 2 : 0,
      (a, b) => edited(a)!.compareTo(edited(b)!),
    ),
    ScoreSort.rating => (
      (s) => s.rating == 0 ? 2 : 0,
      (a, b) => a.rating.compareTo(b.rating),
    ),
    ScoreSort.difficulty => (
      (s) => s.difficulty == 0 ? 2 : 0,
      (a, b) => a.difficulty.compareTo(b.difficulty),
    ),
    // Text that isn't a key after real keys, then no key.
    ScoreSort.key => (
      (s) => s.keySignature.trim().isEmpty
          ? 2
          : keyRank(s.keySignature) == null
          ? 1
          : 0,
      (a, b) => compareKeys(a.keySignature, b.keySignature),
    ),
  };
  list.sort((a, b) {
    final (x, y) = (tier(a), tier(b));
    if (x != y) return x.compareTo(y);
    if (x < 2) {
      final by = compare(a, b);
      if (by != 0) return ascending ? by : -by;
    }
    return byTitle(a, b);
  });
}

/// Compares [list]'s scores by when they were last read, on their own or in
/// a setlist; never read before any that were.
int Function(Score, Score) _byPlayed(List<Score> list) {
  final lastPlayed = LastPlayed.lookUp();
  // Looked up once per score, not on every comparison.
  final played = {
    for (final s in list) s.id: lastPlayed(s)?.millisecondsSinceEpoch ?? -1,
  };
  return (a, b) => played[a.id]!.compareTo(played[b.id]!);
}

/// Each text's collation, worked out once rather than on every comparison
/// of every sort. For one language.
final _collation = <String, (int, String)>{};
String? _collationFor;

const _letters = {'c': 0, 'd': 2, 'e': 4, 'f': 5, 'g': 7, 'a': 9, 'b': 11};

/// What may stand between the parts of a key: "A-flat major", "C-minor".
final _keyGap = RegExp(r'^[\s\-\u2010-\u2013]+');

/// Where key [text] ("B♭ major", "F#m", "A-flat minor") falls in C to B order:
/// its tonic's semitone above C, times two, plus one for minor. Null when
/// it doesn't start with a note name.
int? keyRank(String text) {
  final t = text.trim().toLowerCase();
  if (t.isEmpty) return null;
  final base = _letters[t[0]];
  if (base == null) return null;
  var rest = t.substring(1).replaceFirst(_keyGap, '');
  var pitch = base;
  if (rest.startsWith('♯') || rest.startsWith('#')) {
    pitch++;
    rest = rest.substring(1);
  } else if (rest.startsWith('♭') || rest.startsWith('b')) {
    pitch--;
    rest = rest.substring(1);
  } else if (rest.startsWith('flat')) {
    pitch--;
    rest = rest.substring(4);
  } else if (rest.startsWith('sharp')) {
    pitch++;
    rest = rest.substring(5);
  }
  rest = rest.replaceFirst(_keyGap, '');
  final minor =
      rest.startsWith('min') ||
      rest.startsWith('moll') ||
      rest == 'm' ||
      (rest.startsWith('m') && !rest.startsWith('maj'));
  return (pitch % 12) * 2 + (minor ? 1 : 0);
}

/// Keys in C to B order, major before minor on the same tonic; text that
/// isn't a key after them (alphabetical), and no key last.
int compareKeys(String a, String b) {
  if (a.trim().isEmpty || b.trim().isEmpty) {
    return (a.trim().isEmpty ? 1 : 0) - (b.trim().isEmpty ? 1 : 0);
  }
  final (x, y) = (keyRank(a), keyRank(b));
  if (x != null && y != null) return x.compareTo(y);
  if (x != null || y != null) return x == null ? 1 : -1;
  return sortKey(a).compareTo(sortKey(b));
}
