part of 'library.dart';

/// Merging the values of a built-in field (composers, genres, tags) across
/// a library: the Fields window.
extension LibraryValues on Library {
  /// Every spelling of [kind] in library [libraryUid], as it stands, with
  /// the scores (items too) that have it.
  Map<String, List<Score>> valueScores(String libraryUid, ValueKind kind) {
    final out = <String, List<Score>>{};
    for (final s in _allInLibrary(libraryUid)) {
      for (final v in kind.of(s).toSet()) {
        if (v.trim().isNotEmpty) (out[v] ??= []).add(s);
      }
    }
    return out;
  }

  /// Gives every score of library [libraryUid] that has one of [from]
  /// (exactly so spelled) [into] instead, those in the Trash too. Kept in
  /// [ValueMerges], for [undoMerge]. Null when no score changes.
  ValueMerge? mergeValues(
    String libraryUid,
    ValueKind kind,
    Iterable<String> from,
    String into,
  ) {
    final to = kind.clean(into);
    final gone = {...from}..remove(to);
    if (to.isEmpty || gone.isEmpty) return null;
    final edited = <Score>[];
    final before = <int, List<String>>{};
    for (final s in _withTrashed) {
      if (!hasOneLibrary && !showsIn(s, libraryUid)) continue;
      final had = kind.of(s);
      if (!had.any(gone.contains)) continue;
      before[s.id] = [...had];
      edited.add(
        kind.put(s, {for (final v in had) gone.contains(v) ? to : v}.toList()),
      );
    }
    if (edited.isEmpty) return null;
    batch(() => _putValues(edited));
    final merge = ValueMerge(
      kind: kind,
      library: libraryUid,
      from: [...gone],
      into: to,
      count: before.keys.where((id) => _live(id) != null).length,
      before: {for (final s in _withTrashed) s.uid: ?before[s.id]},
    );
    ValueMerges.shared.add(merge);
    return merge;
  }

  /// Puts back the values [m] took away, on the scores that still have the
  /// name it gave them. What else was changed since stays.
  void undoMerge(ValueMerge m) {
    if (!ValueMerges.shared.has(m)) return;
    final edited = <Score>[];
    for (final s in _withTrashed) {
      final had = m.before[s.uid];
      final now = m.kind.of(s);
      if (had == null || !now.contains(m.into)) continue;
      final back = {
        for (final v in now)
          if (v == m.into)
            ...had.where((h) => h == m.into || m.from.contains(h))
          else
            v,
      };
      edited.add(m.kind.put(s, back.toList()));
    }
    batch(() => _putValues(edited));
    ValueMerges.shared.remove(m);
  }
}
