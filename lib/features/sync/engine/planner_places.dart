part of 'planner.dart';

/// Places in setlists of scores a sync brings back. Erasing a score takes
/// it out of every setlist without that being a change to them.
extension on Planner {
  /// The erased scores this sync adds to [side] again.
  Set<String> _comingBack(SyncSide side) => {
    for (final op in plan.of(side).ops)
      if (op is PutScore &&
          op.isNew &&
          _snap(side).goneScores.containsKey(op.score.uid))
        op.score.uid,
  };

  /// Setlist [mine] with the places [theirs] still has for the scores that
  /// come [back].
  SideGroup _placesBack(SideGroup mine, SideGroup theirs, Set<String> back) {
    if (back.isEmpty) return mine;
    final own = mine.entries;
    final other = theirs.entries;
    final had = [for (final e in own) e['u']];
    // Those it has no place for (a score can be in a setlist twice).
    final missing = {
      for (final (i, e) in other.indexed)
        if (back.contains(e['u']) && !had.remove(e['u'])) i,
    };
    if (missing.isEmpty) return mine;
    bool same(Map<String, Object?> a, Map<String, Object?> b) =>
        a['u'] == null ? b['u'] == null && a['n'] == b['n'] : a['u'] == b['u'];
    // Each after what's before it there.
    final entries = [...own];
    for (final i in missing) {
      var at = 0;
      for (var k = i - 1; k >= 0 && at == 0; k--) {
        at = entries.lastIndexWhere((e) => same(e, other[k])) + 1;
      }
      entries.insert(at, other[i]);
    }
    return SideGroup(
      uid: mine.uid,
      name: mine.name,
      at: mine.at,
      data: {...mine.data, 'entries': entries},
    );
  }

  /// Settles setlist [ga] here and [gb] there.
  Future<void> _setlist(SideGroup ga, SideGroup gb) async {
    final a = _placesBack(ga, gb, _comingBack(SyncSide.here));
    final b = _placesBack(gb, ga, _comingBack(SyncSide.there));
    SyncSide? winner;
    if (_keyOf(a) != _keyOf(b)) {
      winner = await _decide(
        MergeQuestion(
          kind: QuestionKind.group,
          uid: ga.uid,
          title: ga.name,
          groupKind: GroupKind.setlist,
          here: a,
          there: b,
          hereAt: ga.at,
          thereAt: gb.at,
        ),
        changed: _changedGroup(GroupKind.setlist, a, b),
      );
      if (winner == null) return;
    }
    for (final side in SyncSide.values) {
      if (!writable(side)) continue;
      final (has, mine, theirs) = side == SyncSide.here
          ? (ga, a, b)
          : (gb, b, a);
      final want = winner == side.other ? theirs : mine;
      if (_keyOf(want) == _keyOf(has)) continue;
      _putGroup(
        side,
        GroupKind.setlist,
        _notesKept(_outdatingGroup(want, has), has),
        isNew: false,
      );
    }
  }
}
