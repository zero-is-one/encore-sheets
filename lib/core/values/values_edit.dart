import 'value_match.dart';

/// The values of a list field across the scores being edited: each value
/// with how many of them have it (all of them, for one score), in the
/// order first seen.
typedef ValueCounts = Map<String, int>;

/// Counts each value across [lists] (one per score); values differing
/// only in case or accents count as one, spelled as first seen.
ValueCounts countValues(Iterable<List<String>> lists) {
  final out = <String, int>{};
  // Each value's spelling in [out], by its folded one.
  final spelled = <String, String>{};
  for (final list in lists) {
    final seen = <String>{};
    for (final v in list) {
      final t = v.trim();
      if (t.isEmpty) continue;
      final folded = foldValue(t);
      if (!seen.add(folded)) continue;
      final key = spelled.putIfAbsent(folded, () => t);
      out[key] = (out[key] ?? 0) + 1;
    }
  }
  return out;
}

/// Those of [counts] to show as chips when there may be thousands: the
/// first [max], and any more that all [of] scores have (so one just added
/// shows).
List<MapEntry<String, int>> shownValues(ValueCounts counts, int of, int max) {
  var n = 0;
  return [
    for (final e in counts.entries)
      if (e.value > 0 && (n++ < max || e.value >= of)) e,
  ];
}

/// [counts] with [value] on all [of] scores (spelled as it already is, if
/// there). [single] keeps it the only value.
ValueCounts withValue(
  ValueCounts counts,
  String value,
  int of, {
  bool single = false,
}) {
  final t = value.trim();
  if (t.isEmpty) return counts;
  final key = counts.keys.where((k) => sameValue(k, t)).firstOrNull ?? t;
  return single ? {key: of} : {...counts, key: of};
}

/// [counts] without [value].
ValueCounts withoutValue(ValueCounts counts, String value) => {
  for (final e in counts.entries)
    if (e.key != value) e.key: e.value,
};

/// What changed between two [ValueCounts] of [of] scores: values every
/// score now has, and values none has any more. Values left on some
/// scores are unchanged.
typedef ValuesChange = ({List<String> added, List<String> removed});

ValuesChange valuesChange(ValueCounts before, ValueCounts after, int of) => (
  added: [
    for (final e in after.entries)
      if (e.value >= of && (before[e.key] ?? 0) < of) e.key,
  ],
  removed: [
    for (final e in before.entries)
      if (e.value > 0 && (after[e.key] ?? 0) == 0) e.key,
  ],
);

/// Whether [c] changes nothing.
bool isNoChange(ValuesChange c) => c.added.isEmpty && c.removed.isEmpty;

/// One score's [values] with [c] applied: removed values out, added ones
/// appended unless already there. A value both removed and added is spelled
/// as added ("Faure" out, "Fauré" in).
List<String> applyValuesChange(List<String> values, ValuesChange c) {
  final kept = [
    for (final v in values)
      if (!c.removed.any((r) => sameValue(r, v))) v,
  ];
  return [
    ...kept,
    for (final a in c.added)
      if (!kept.any((v) => sameValue(v, a))) a,
  ];
}
