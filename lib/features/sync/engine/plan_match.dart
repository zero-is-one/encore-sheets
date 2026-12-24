part of 'planner.dart';

/// Matching what the two sides hold under different uids.
extension on Planner {
  /// Pairs scores only one side knows by uid whose PDFs are identical; of
  /// several, the one with the same title, if just one has. A pair takes
  /// one uid on both sides from now on ([ReUid]).
  void _match() {
    bool unmatched(SideScore s, Snapshot other) =>
        !s.isItem &&
        s.pdf != null &&
        !other.scores.containsKey(s.uid) &&
        !other.goneScores.containsKey(s.uid);
    final byHash = <String, List<SideScore>>{};
    for (final s in there.scores.values) {
      if (unmatched(s, here)) byHash.putIfAbsent(s.pdf!.hash, () => []).add(s);
    }
    if (byHash.isEmpty) return;
    final taken = <String>{};
    for (final s in [...here.scores.values]) {
      if (!unmatched(s, there)) continue;
      final candidates = [
        for (final c in byHash[s.pdf!.hash] ?? const <SideScore>[])
          if (!taken.contains(c.uid)) c,
      ];
      if (candidates.isEmpty) continue;
      String? pick;
      if (candidates.length == 1) {
        pick = candidates.single.uid;
      } else {
        final named = candidates.where((c) => sameValue(c.title, s.title));
        if (named.length == 1) pick = named.single.uid;
      }
      if (pick == null) continue;
      taken.add(pick);
      _unify(s.uid, pick);
    }
  }

  /// Which of two uids of one thing both sides use from now on: the
  /// smaller, or the one on the side that may not change. A folder keeps its
  /// own, also when only it may change: the other devices that sync with it
  /// know the thing by it, and here a uid is nothing one sees.
  String _oneUid(String hereUid, String thereUid) =>
      thereIsFolder || !writable(SyncSide.there)
      ? thereUid
      : !writable(SyncSide.here)
      ? hereUid
      : hereUid.compareTo(thereUid) <= 0
      ? hereUid
      : thereUid;

  /// Gives this side's score [hereUid] and the other side's [thereUid] one
  /// uid.
  void _unify(String hereUid, String thereUid) {
    final uid = _oneUid(hereUid, thereUid);
    _paired.add(uid);
    for (final (side, own) in [
      (SyncSide.here, hereUid),
      (SyncSide.there, thereUid),
    ]) {
      final snap = _snap(side);
      var old = own;
      if (own == uid) {
        // Setlists here may wait for the score under the other uid.
        final other = uid == hereUid ? thereUid : hereUid;
        final waits = snap.setlists.values.any(
          (l) => l.entries.any((e) => e['u'] == other),
        );
        if (!waits || snap.scores.containsKey(other)) continue;
        old = other;
      }
      if (own != uid || writable(side)) {
        plan.of(side).ops.add(ReUid(from: old, to: uid));
      }
      _rerecorded[side]!.addAll(renameScore(snap, old, uid));
    }
    _log(SyncEventKind.matched, name: here.scores[uid]?.title ?? '');
  }

  /// Pairs categories of one library that both sides made under one name:
  /// neither knows of the other's.
  void _matchCategories() {
    for (final uid in here.libraries.keys) {
      final (a, b) = (here.libraries[uid]!, there.libraries[uid]);
      if (b == null || SyncSide.values.any((s) => _left(s, Lane.groups, uid))) {
        continue;
      }
      List<ScoreCategoryName> only(SideGroup g, SideGroup other) => [
        for (final c in (g.data['categories'] as List?) ?? const [])
          if (c case {'uid': final String uid, 'name': final String name}
              when !other.records!.containsKey('$categoryItem$uid'))
            (uid: uid, name: name),
      ];
      final theirs = only(b, a);
      for (final c in only(a, b)) {
        final same = theirs.where((x) => sameValue(x.name, c.name));
        if (same.length != 1) continue;
        final other = same.single;
        theirs.remove(other);
        final now = _oneUid(c.uid, other.uid);
        final side = now == c.uid ? SyncSide.there : SyncSide.here;
        final changed = renameCategory(
          _snap(side),
          now == c.uid ? other.uid : c.uid,
          now,
        );
        _rerecorded[side]!.addAll(changed);
        _rewritten[side]!.addAll(changed);
      }
    }
  }
}

typedef ScoreCategoryName = ({String uid, String name});
