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

  /// The side whose [section] wins because the other's was never edited: of
  /// two imports of one PDF paired just now, the one worked on isn't undone
  /// by the later import. Null when that doesn't settle it.
  SyncSide? _editedOne(SideScore a, SideScore b, ScoreSection section) {
    if (options.rule != MergeRule.newest || !_paired.contains(a.uid)) {
      return null;
    }
    final (here, there) = (_asImported(a, section), _asImported(b, section));
    if (here == there) return null;
    return here ? SyncSide.there : SyncSide.here;
  }

  /// Whether [section] of [s] is as the import left it: an import dates
  /// every part alike (the crops and bookmarks it finds, moments later), and
  /// an edit dates its own later.
  static bool _asImported(SideScore s, ScoreSection section) {
    final at = s.sections[section]?.at.subtract(const Duration(seconds: 5));
    return at == null || s.sections.values.every((v) => v.at.isAfter(at));
  }

  /// Gives this side's score [hereUid] and the other side's [thereUid] one
  /// uid: the smaller, or the one on the side that may not change. A folder
  /// keeps its own: the other devices that sync with it know the score by it.
  void _unify(String hereUid, String thereUid) {
    final String uid;
    if (!writable(SyncSide.here)) {
      uid = hereUid;
    } else if (!writable(SyncSide.there) || thereIsFolder) {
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
