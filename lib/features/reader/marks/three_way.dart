/// Matching two copies of a list of marks (one from a score window, one
/// here), and putting what changed in one into the other.
library;

/// For each of [a], the index in [b] of the same mark, or null. [same] are
/// the ways to tell, the surest first: each looks through what the ones
/// before left over. [lastOne]: one left in each is the same, changed
/// altogether.
List<int?> pairUp<T>(
  List<T> a,
  List<T> b,
  List<bool Function(T a, T b)> same, {
  bool lastOne = false,
}) {
  final out = List<int?>.filled(a.length, null);
  final left = [for (var j = 0; j < b.length; j++) j];
  for (final test in same) {
    for (var i = 0; i < a.length; i++) {
      if (out[i] != null) continue;
      final at = left.indexWhere((j) => test(a[i], b[j]));
      if (at >= 0) out[i] = left.removeAt(at);
    }
  }
  if (lastOne && left.length == 1) {
    final open = [
      for (final (i, j) in out.indexed)
        if (j == null) i,
    ];
    if (open.length == 1) out[open.single] = left.single;
  }
  return out;
}

/// Puts in [into] what changed from [was] to [now], leaving the rest of it:
/// added ones go in beside their neighbour, deleted ones go, and [take]
/// brings over what changed in one. A change to one no longer in [into] is
/// dropped, or with [keepLost] goes in as a new one. Returns, for each of
/// [now], the one it is in [into] (null: dropped).
List<T?> mergeChanges<T extends Object>({
  required List<T> into,
  required List<T> was,
  required List<T> now,
  required List<bool Function(T a, T b)> same,
  required void Function(T into, T was, T now) take,
  bool keepLost = false,
}) {
  final changed = pairUp(was, now, same, lastOne: true);
  final here = pairUp(was, into, same);
  final placed = List<T?>.filled(now.length, null);
  final dropped = <int>{};
  final gone = <T>[];
  for (final (i, old) in was.indexed) {
    final n = changed[i];
    final at = here[i];
    if (at == null) {
      if (n == null) continue;
      // Unchanged there, deleted here: it stays deleted.
      if (!keepLost || same.first(old, now[n])) dropped.add(n);
    } else if (n == null) {
      gone.add(into[at]);
    } else {
      take(into[at], old, now[n]);
      placed[n] = into[at];
    }
  }
  into.removeWhere((x) => gone.any((g) => identical(g, x)));
  int indexOf(T? mark) =>
      mark == null ? -1 : into.indexWhere((x) => identical(x, mark));
  for (final (n, mark) in now.indexed) {
    if (placed[n] != null || dropped.contains(n)) continue;
    // Here already, added on both sides.
    final twin = into
        .where((x) => same.first(x, mark))
        .where((x) => !placed.any((p) => identical(p, x)))
        .firstOrNull;
    if (twin == null) {
      final before = n == 0 ? -1 : indexOf(placed[n - 1]);
      final at = n > 0 && before < 0 ? into.length : before + 1;
      into.insert(at, mark);
    }
    placed[n] = twin ?? mark;
  }
  return placed;
}
