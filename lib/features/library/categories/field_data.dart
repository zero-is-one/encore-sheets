import 'package:flutter/foundation.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/values/look_alikes.dart';
import '../../../core/values/value_merges.dart';
import '../../../core/values/value_vocab.dart';
import '../../reader/browse/index_collation.dart';

/// One built-in field (composers, genres or tags) of a library as the
/// Fields window shows it: its names, who has them, and the look-alikes.
class FieldData {
  FieldData._(this.kind, this.scores, this.names, this._counts, this.alike);

  /// [was]: the same field as last worked out. Its look-alikes are used
  /// again while the names and their counts are the same.
  factory FieldData.of(String libraryUid, ValueKind kind, {FieldData? was}) {
    final scores = Library.shared.valueScores(libraryUid, kind);
    final counts = {for (final e in scores.entries) e.key: e.value.length};
    String surname(String name) => name.trim().split(' ').last;
    final names = scores.keys.toList()
      ..sort((a, b) {
        if (kind == ValueKind.composers) {
          final by = compareIndexed(surname(a), surname(b));
          if (by != 0) return by;
        }
        return compareIndexed(a, b);
      });
    final merges = ValueMerges.shared;
    return FieldData._(
      kind,
      scores,
      names,
      counts,
      was != null && mapEquals(was._counts, counts)
          ? was.alike
          : findLookAlikes(
              counts,
              names: kind == ValueKind.composers,
              apart: (a, b) => merges.areApart(kind, a, b),
            ),
    );
  }

  final ValueKind kind;

  /// Every name as it's spelled, with the scores that have it.
  final Map<String, List<Score>> scores;

  /// The names in alphabetical order, composers by surname.
  final List<String> names;
  final Map<String, int> _counts;

  /// Names that are probably one, still to be answered.
  final List<LookAlikes> alike;

  int count(String name) => scores[name]?.length ?? 0;

  /// How many scores change when [from] becomes [into].
  int changed(Set<String> from, String into) => {
    for (final n in from)
      if (n != into)
        for (final s in scores[n] ?? const <Score>[]) s.id,
  }.length;

  /// How many scores have more than one of [names], and one of them after
  /// a merge.
  int both(Set<String> names) {
    final seen = <int>{}, twice = <int>{};
    for (final n in names) {
      for (final s in scores[n] ?? const <Score>[]) {
        if (!seen.add(s.id)) twice.add(s.id);
      }
    }
    return twice.length;
  }
}
