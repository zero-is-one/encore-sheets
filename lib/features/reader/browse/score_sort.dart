import '../../../core/sample_data/sample_library.dart';
import 'browse_models.dart';
import 'score_sections.dart';

/// Sorts [list] in place in [sort] order. Scores missing the sorted value
/// (no date, rating, difficulty or key) go last; ties go by title.
void sortScores(List<Score> list, ScoreSort sort) {
  int byTitle(Score a, Score b) => compareIndexed(a.title, b.title);
  switch (sort) {
    case ScoreSort.title:
      list.sort(byTitle);
    case ScoreSort.composer:
      // Surname first; composer then title keep each composer's scores
      // together and in order.
      list.sort((a, b) {
        final bySurname = compareIndexed(a.composerSurname, b.composerSurname);
        if (bySurname != 0) return bySurname;
        final byComposer = sortKey(a.composer).compareTo(sortKey(b.composer));
        return byComposer != 0 ? byComposer : byTitle(a, b);
      });
    case ScoreSort.added:
      list.sort((a, b) => _newestFirst(a.addedAt, b.addedAt, a, b));
    case ScoreSort.edited:
      list.sort(
        (a, b) => _newestFirst(
          a.updatedAt ?? a.addedAt,
          b.updatedAt ?? b.addedAt,
          a,
          b,
        ),
      );
    case ScoreSort.rating:
      // Most stars first.
      list.sort((a, b) {
        final by = _setFirst(a.rating, b.rating, (x, y) => y.compareTo(x));
        return by != 0 ? by : byTitle(a, b);
      });
    case ScoreSort.difficulty:
      // Easiest first.
      list.sort((a, b) {
        final by = _setFirst(a.difficulty, b.difficulty, (x, y) => x - y);
        return by != 0 ? by : byTitle(a, b);
      });
    case ScoreSort.key:
      list.sort((a, b) {
        final by = compareKeys(a.keySignature, b.keySignature);
        return by != 0 ? by : byTitle(a, b);
      });
  }
}

int _newestFirst(DateTime? x, DateTime? y, Score a, Score b) {
  if (x == null || y == null) {
    if (x != y) return x == null ? 1 : -1;
  } else {
    final by = y.compareTo(x);
    if (by != 0) return by;
  }
  return compareIndexed(a.title, b.title);
}

/// Compares two 1-based values with [by], 0 (not set) after every set one.
int _setFirst(int x, int y, int Function(int, int) by) {
  if (x == 0 || y == 0) return (x == 0 ? 1 : 0) - (y == 0 ? 1 : 0);
  return by(x, y);
}

const _letters = {'c': 0, 'd': 2, 'e': 4, 'f': 5, 'g': 7, 'a': 9, 'b': 11};

/// Where key [text] ("B♭ major", "F#m", "A minor") falls in C to B order:
/// its tonic's semitone above C, times two, plus one for minor. Null when
/// it doesn't start with a note name.
int? keyRank(String text) {
  final t = text.trim().toLowerCase();
  if (t.isEmpty) return null;
  final base = _letters[t[0]];
  if (base == null) return null;
  var rest = t.substring(1).trimLeft();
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
  rest = rest.trim();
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
