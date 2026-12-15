import '../../../core/sample_data/sample_library.dart';
import 'browse_models.dart';
import 'score_sections.dart';

/// [list] sorted by [sort]: [ascending] is A to Z (names) or oldest first
/// (dates). Setlists missing the sorted value (never played, no date) go
/// last either way; ties go by name, A to Z. [SetlistSort.mine] leaves
/// [list] as it is: that order comes from the folders (`setlistTreeRows`).
List<Setlist> sortSetlists(
  List<Setlist> list, {
  required SetlistSort sort,
  required bool ascending,
}) {
  int byName(Setlist a, Setlist b) => compareIndexed(a.name, b.name);
  int ordered(int by) => ascending ? by : -by;

  int by<T>(
    Setlist a,
    Setlist b,
    T? Function(Setlist) of,
    int Function(T, T) cmp,
  ) {
    final (x, y) = (of(a), of(b));
    if (x == null || y == null) {
      if ((x == null) != (y == null)) return x == null ? 1 : -1;
    } else {
      final c = ordered(cmp(x, y));
      if (c != 0) return c;
    }
    return byName(a, b);
  }

  int byDate(DateTime x, DateTime y) => x.compareTo(y);

  if (sort == SetlistSort.mine) return list;
  final sorted = [...list];
  sorted.sort(
    (a, b) => switch (sort) {
      SetlistSort.mine => 0,
      SetlistSort.name => ordered(byName(a, b)),
      SetlistSort.played => by(a, b, (l) => l.playedAt, byDate),
      SetlistSort.added => by(a, b, (l) => l.addedAt, byDate),
      SetlistSort.edited => by(a, b, (l) => l.updatedAt ?? l.addedAt, byDate),
    },
  );
  return sorted;
}
