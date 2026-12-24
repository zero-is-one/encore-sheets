part of 'planner.dart';

/// Matching scores the two sides hold under different uids.
extension on Planner {
  /// Pairs scores only one side knows by uid whose PDFs are identical; of
  /// several, the one with the same title, if just one has. A pair takes
  /// one uid on both sides from now on ([ReUid]).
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
      } else {
        final named = candidates.where((c) => sameValue(c.title, s.title));
        if (named.length == 1) pick = named.single.uid;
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
    final (here, there) = (_workedOn(a, section), _workedOn(b, section));
    // Maybe both: what only one has was entered there.
    if (here == there) {
      if (here != 1) return null;
      final (x, y) = (_hasMore(a, b), _hasMore(b, a));
      if (x == y) return null;
      return x ? SyncSide.here : SyncSide.there;
    }
    return here > there ? SyncSide.here : SyncSide.there;
  }

  /// Whether [section] of [s] was edited since its import (2), which dates
  /// every part alike, or not (0). 1: it may be, but older versions of the
  /// app dated the crops, bookmarks, genre and key of an import moments
  /// later too, and it holds nothing else.
  static int _workedOn(SideScore s, ScoreSection section) {
    final v = s.sections[section];
    if (v == null) return 0;
    bool since(Duration d) =>
        s.sections.values.any((x) => v.at.difference(x.at) > d);
    if (!since(Duration.zero)) return 0;
    if (section != ScoreSection.details || since(const Duration(seconds: 5))) {
      return 2;
    }
    final d = (v.data as Map?) ?? const {};
    final marks = (d['marks'] as Map?) ?? const {};
    final found = [marks['crops'], marks['bookmarks'], d['era'], d['key']];
    final practice = practiceView(d['practice'], d['key']);
    final own = [d['rating'], d['difficulty'], practice];
    return found.any(_has) && !own.any(_has) ? 1 : 2;
  }

  /// Whether the details of [a] have something in them that those of [b]
  /// lack, but for what an import finds in the PDF by itself.
  static bool _hasMore(SideScore a, SideScore b) {
    Map<Object?, Object?> own(SideScore s) {
      final d = (s.sections[ScoreSection.details]?.data as Map?) ?? const {};
      final marks = (d['marks'] as Map?) ?? const {};
      return {
        for (final MapEntry(:key, :value) in d.entries)
          if (!const {'marks', 'era', 'key', 'practice'}.contains(key))
            key: value,
        'practice': practiceView(d['practice'], d['key']),
        for (final MapEntry(:key, :value) in marks.entries)
          if (!const {'crops', 'bookmarks'}.contains(key)) 'marks/$key': value,
      };
    }

    final theirs = own(b);
    return own(a).entries.any((e) => _has(e.value) && !_has(theirs[e.key]));
  }

  static bool _has(Object? x) => switch (x) {
    final String t => t.isNotEmpty,
    final num n => n != 0,
    final bool on => on,
    final Iterable<Object?> l => l.isNotEmpty,
    final Map<Object?, Object?> m => m.isNotEmpty,
    _ => x != null,
  };

  /// Gives this side's score [hereUid] and the other side's [thereUid] one
  /// uid: the smaller, or the one on the side that may not change. A folder
  /// keeps its own, also when only it may change: the other devices that
  /// sync with it know the score by it, and here a uid is nothing one sees.
  void _unify(String hereUid, String thereUid) {
    final String uid;
    if (thereIsFolder || !writable(SyncSide.there)) {
      uid = thereUid;
    } else if (!writable(SyncSide.here)) {
      uid = hereUid;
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
