part of 'planner.dart';

/// Matching scores the two sides hold under different uids.
extension on Planner {
  /// Pairs scores only one side knows by uid whose PDFs are identical,
  /// asking when several could be the one. A pair takes one uid on both
  /// sides from now on ([ReUid]).
  Future<void> _match() async {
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
      } else if (asker case final a?) {
        pick = await a.whichScore(s, SyncSide.there, candidates);
      } else {
        plan.unanswered++;
      }
      if (pick == null) continue;
      taken.add(pick);
      _unify(s.uid, pick);
    }
  }

  /// Gives this side's score [hereUid] and the other side's [thereUid] one
  /// uid: the smaller, or the one on the side that may not change.
  void _unify(String hereUid, String thereUid) {
    final String uid;
    if (!writable(SyncSide.here)) {
      uid = hereUid;
    } else if (!writable(SyncSide.there)) {
      uid = thereUid;
    } else {
      uid = hereUid.compareTo(thereUid) <= 0 ? hereUid : thereUid;
    }
    _paired.add(uid);
    for (final (side, old) in [
      (SyncSide.here, hereUid),
      (SyncSide.there, thereUid),
    ]) {
      if (old == uid) {
        // Setlists here may wait for the score under the other uid.
        final other = uid == hereUid ? thereUid : hereUid;
        final snap = _snap(side);
        final waits = snap.setlists.values.any(
          (l) => l.entries.any((e) => e['u'] == other),
        );
        if (!waits || snap.scores.containsKey(other)) continue;
        renameScore(snap, other, uid);
        if (writable(side)) {
          plan.of(side).ops.add(ReUid(from: other, to: uid));
        }
        continue;
      }
      plan.of(side).ops.add(ReUid(from: old, to: uid));
      renameScore(_snap(side), old, uid);
    }
    _log(SyncEventKind.matched, name: here.scores[uid]?.title ?? '');
  }
}
