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

  /// Setlist [mine] of [side] in the library it's in on the other side
  /// ([theirs]), when it's in none because that was deleted and comes back.
  SideGroup _libraryBack(SyncSide side, SideGroup mine, SideGroup theirs) {
    final library = theirs.data['library'];
    if ((mine.data['library'] ?? '') != '' ||
        !_librariesBack[side]!.contains(library)) {
      return mine;
    }
    plan.clearedPlaces[mine.uid] = setlistPieces(mine)['place']!;
    return SideGroup(
      uid: mine.uid,
      name: mine.name,
      at: mine.at,
      data: {...mine.data, 'library': library},
    );
  }

  /// Whether [a] and [b] have the same scores and empty slots in the same
  /// places, whatever the slots' notes.
  bool _sameSequence(SideGroup a, SideGroup b) =>
      contentKey([for (final e in a.entries) e['u']]) ==
      contentKey([for (final e in b.entries) e['u']]);

  /// Setlist [a] here and [b] there with each piece from the side it's
  /// settled for (null: they have the same).
  SideGroup _merged(
    SideGroup a,
    SideGroup b, {
    SyncSide? list,
    SyncSide? text,
    SyncSide? slots,
    SyncSide? place,
  }) {
    SideGroup of(SyncSide side) => side == SyncSide.here ? a : b;
    final picks = {?list, ?text, ?slots, ?place};
    if (picks.length == 1) return of(picks.single);
    final from = of(list ?? slots ?? SyncSide.here);
    final noted = of(slots ?? list ?? SyncSide.here);
    final placed = of(place ?? SyncSide.here);
    return SideGroup(
      uid: from.uid,
      name: from.name,
      at: _after(a.at, b.at),
      data: {
        for (final e in from.data.entries)
          if (!setlistPlace.contains(e.key)) e.key: e.value,
        'notes': of(text ?? SyncSide.here).data['notes'] ?? '',
        for (final k in setlistPlace) k: ?placed.data[k],
        if (!identical(noted, from))
          'entries': _sameSequence(a, b)
              ? noted.entries
              : _slotNotesKept(from.entries, noted.entries, merged: true),
      },
    );
  }

  /// Settles setlist [ga] here and [gb] there. The folder and library it's
  /// in go by the side that changed them since the last sync, and so do its
  /// notes, those of its empty slots, and its name and order; asked about or
  /// mirrored, they go together.
  Future<void> _setlist(SideGroup ga, SideGroup gb) async {
    final a = _libraryBack(
      SyncSide.here,
      _placesBack(ga, gb, _comingBack(SyncSide.here)),
      gb,
    );
    final b = _libraryBack(
      SyncSide.there,
      _placesBack(gb, ga, _comingBack(SyncSide.there)),
      ga,
    );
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
    SideGroup? want;
    if (_piecewise) {
      const kind = GroupKind.setlist;
      final (pa, pb) = (setlistPieces(a), setlistPieces(b));
      final was = piecesWere(
        memory?.groups,
        SyncMemory.groupPart(kind, ga.uid),
        (groupKeyOf(kind, a), pa),
        (groupKeyOf(kind, b), pb),
      );
      Future<SyncSide?> from(String name) async => pa[name] == pb[name]
          ? null
          : settle(changed: Planner._onlyChangedIn([name], was, pa, pb));
      final list = await from('list');
      final text = options.notes ? await from('text') : null;
      final slots = !options.notes
          ? null
          : pa['slots'] == pb['slots'] && _sameSequence(a, b)
          ? await from('slotOrder')
          : await from('slots');
      final place = await from('place');
      if ((list ?? text ?? slots ?? place) != null) {
        want = _merged(
          a,
          b,
          list: list,
          text: text,
          slots: slots,
          place: place,
        );
      }
    } else if (_keyOf(a) != _keyOf(b)) {
      final winner = await settle(
        changed: _changedGroup(GroupKind.setlist, a, b),
      );
      if (winner == null) return;
      want = winner == SyncSide.here ? a : b;
    }
    for (final side in SyncSide.values) {
      if (!writable(side)) continue;
      final (has, mine) = side == SyncSide.here ? (ga, a) : (gb, b);
      final to = want ?? mine;
      if (_keyOf(to) == _keyOf(has)) continue;
      _putGroup(
        side,
        GroupKind.setlist,
        _notesKept(_outdatingGroup(to, has), has),
        isNew: false,
      );
    }
  }
}
