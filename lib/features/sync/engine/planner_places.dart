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
    // Each after what's before it there: the same one, when that's in it
    // more than once.
    final entries = [...own];
    for (final i in missing) {
      var at = 0;
      for (var k = i - 1; k >= 0 && at == 0; k--) {
        final nth = other.take(k).where((e) => same(e, other[k])).length;
        final places = [
          for (final (n, e) in entries.indexed)
            if (same(e, other[k])) n + 1,
        ];
        if (places.isNotEmpty) at = places.elementAtOrNull(nth) ?? places.last;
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

  /// Settles setlist [ga] here and [gb] there. The folder and library it's
  /// in go by the side that changed them since the last sync, and so do its
  /// name, notes and order; asked about or mirrored, they go together.
  Future<void> _setlist(SideGroup ga, SideGroup gb) async {
    final a = _placesBack(ga, gb, _comingBack(SyncSide.here));
    final b = _placesBack(gb, ga, _comingBack(SyncSide.there));
    Future<SyncSide?> settle({SyncSide? changed}) => _decide(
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
      changed: changed,
    );
    SyncSide? list;
    SyncSide? place;
    if (_piecewise) {
      const kind = GroupKind.setlist;
      final (pa, pb) = (setlistPieces(a), setlistPieces(b));
      final was = piecesWere(
        memory?.groups,
        SyncMemory.groupPart(kind, ga.uid),
        (groupKeyOf(kind, a), pa),
        (groupKeyOf(kind, b), pb),
      );
      Future<SyncSide?> from(List<String> names) async =>
          names.every((n) => pa[n] == pb[n])
          ? null
          : settle(changed: Planner._onlyChangedIn(names, was, pa, pb));
      list = await from(['list', if (options.notes) 'notes']);
      place = await from(const ['place']);
    } else if (_keyOf(a) != _keyOf(b)) {
      list = place = await settle(
        changed: _changedGroup(GroupKind.setlist, a, b),
      );
      if (list == null) return;
    }
    for (final side in SyncSide.values) {
      if (!writable(side)) continue;
      final (has, mine, theirs) = side == SyncSide.here
          ? (ga, a, b)
          : (gb, b, a);
      final from = list == side.other ? theirs : mine;
      final placed = switch (place) {
        null => from,
        final s => s == side ? mine : theirs,
      };
      final want = identical(placed, from)
          ? from
          : SideGroup(
              uid: from.uid,
              name: from.name,
              // Dated as the other side if that has it already.
              at: list == null && place == side.other
                  ? theirs.at
                  : _after(ga.at, gb.at),
              data: {
                for (final e in from.data.entries)
                  if (!setlistPlace.contains(e.key)) e.key: e.value,
                for (final k in setlistPlace) k: ?placed.data[k],
              },
            );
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
