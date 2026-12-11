/// Keys that keep a list in order in the database (ascending), changing as
/// few rows as it can when the list is rearranged.
library;

/// Sort keys for [order] (ids, first to last), given the keys they had
/// ([old]; a new id has none). Keeps the longest run of old keys that's
/// still in order and gives the others keys between their neighbors, so
/// moving one score to the front, adding one or removing one changes one
/// key. Renumbers 0, 1, 2… when there's no room between two keys.
Map<T, double> sortKeys<T>(List<T> order, Map<T, double> old) {
  final kept = _longestRising([for (final id in order) old[id]]);
  final out = <T, double>{};
  var i = 0;
  while (i < order.length) {
    if (kept.contains(i)) {
      out[order[i]] = old[order[i]]!;
      i++;
      continue;
    }
    // A run of ids needing keys, between two kept keys (or an end).
    var end = i;
    while (end < order.length && !kept.contains(end)) {
      end++;
    }
    final before = i > 0 ? out[order[i - 1]] : null;
    final after = end < order.length ? old[order[end]] : null;
    final n = end - i;
    final double lo;
    final double step;
    if (before == null && after == null) {
      (lo, step) = (0, 1);
    } else if (before == null) {
      (lo, step) = (after! - n, 1);
    } else if (after == null) {
      (lo, step) = (before + 1, 1);
    } else {
      step = (after - before) / (n + 1);
      lo = before + step;
    }
    if (step <= 1e-9) return _renumbered(order);
    for (var k = 0; k < n; k++) {
      out[order[i + k]] = lo + k * step;
    }
    i = end;
  }
  return out;
}

Map<T, double> _renumbered<T>(List<T> order) => {
  for (final (i, id) in order.indexed) id: i.toDouble(),
};

/// Indexes of a longest strictly rising run of [keys] (nulls never in it).
Set<int> _longestRising(List<double?> keys) {
  // tails[k]: index ending the best run of length k + 1 found so far.
  final tails = <int>[];
  final prev = List<int>.filled(keys.length, -1);
  for (var i = 0; i < keys.length; i++) {
    final k = keys[i];
    if (k == null) continue;
    var lo = 0;
    var hi = tails.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (keys[tails[mid]]! < k) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo > 0) prev[i] = tails[lo - 1];
    if (lo == tails.length) {
      tails.add(i);
    } else {
      tails[lo] = i;
    }
  }
  final out = <int>{};
  var at = tails.isEmpty ? -1 : tails.last;
  while (at >= 0) {
    out.add(at);
    at = prev[at];
  }
  return out;
}
