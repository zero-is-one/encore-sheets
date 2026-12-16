part of 'ensemble_session.dart';

/// Following: fetching the scores the leader offers, the one being played
/// first, one at a time. They're kept in [SharedScores], so a lost
/// connection never takes the music away, and a file that was cut off goes
/// on from where it stopped.
extension EnsembleReceive on Ensemble {
  SharedSession? get _sharedSession => switch (sessionId) {
    final id? => store.session(id),
    null => null,
  };

  /// The leader's version of score [uid], once it's here.
  Score? sharedScore(String uid) => _sharedSession?.entryFor(uid)?.score;

  /// How many of the scores the leader sends are here, of how many.
  (int ready, int total) get received => (
    _offered.where((o) => sharedScore(o.uid) != null).length,
    _offered.length,
  );

  /// The leader's version of the score it's on is on its way.
  bool get coming {
    final st = state;
    return role == EnsembleRole.follow &&
        st != null &&
        _expects(st.uid) &&
        sharedScore(st.uid) == null;
  }

  /// This device reads the leader's version of score [uid], here or still
  /// coming: one it was offered, or just asked for. Not where it can't be
  /// had.
  bool _expects(String uid) =>
      !noSpace &&
      SharedScores.available &&
      !_hopeless.contains(uid) &&
      (_asked.contains(uid) || _offered.any((o) => o.uid == uid));

  /// Read leader's can be offered: the leader is there, and its score can
  /// be sent here.
  bool get canReadLeaders =>
      _leader != null &&
      leaderVersion >= 2 &&
      !leaderRemote &&
      !noSpace &&
      SharedScores.available &&
      !_hopeless.contains(state?.uid);

  /// Read leader's: asks for the leader's version of the score it's on, for
  /// this session.
  void readLeaders() {
    final st = state;
    final leader = _leader;
    if (st == null || leader == null) return;
    _asked.add(st.uid);
    leader.send({'t': EnsembleMsg.want, 'uid': st.uid});
    _notify();
  }

  void _heardOffer(Map<Object?, Object?> m) {
    _offered = [
      for (final s in (m['scores'] as List?) ?? const [])
        if (s is Map)
          (uid: s['uid'] as String? ?? '', title: s['title'] as String? ?? ''),
    ];
    _hopeless.clear();
    _asked.clear();
    _pump();
    _tellProgress();
  }

  void _heardItem(Map<Object?, Object?> m) {
    final item = IncomingScore.fromJson(m);
    if (item == null) return;
    _items[item.uid] = item;
    _pump();
  }

  bool _has(IncomingScore i) {
    final entry = _sharedSession?.entryFor(i.uid);
    return entry != null && entry.hash == i.pdf && entry.extraHash == i.extra;
  }

  /// Starts on the next score to fetch. The one the leader is on goes
  /// before one already under way.
  void _pump() {
    if (_leader == null || !SharedScores.available || noSpace) return;
    final order = [
      ?state?.uid,
      for (final o in _offered) o.uid,
    ].where((uid) => _offered.any((o) => o.uid == uid));
    IncomingScore? next;
    for (final uid in order) {
      final item = _items[uid];
      if (item == null || _hopeless.contains(uid) || _has(item)) continue;
      next = item;
      break;
    }
    if (_fetching case (:final uid, :final fetch)?) {
      if (next == null || next.uid == uid || next.uid != state?.uid) return;
      // It stops where it is, and the next is begun from there.
      _stoppedForOther = true;
      return fetch?.stop();
    }
    if (next != null) unawaited(_fetchScore(next));
  }

  Future<void> _fetchScore(IncomingScore item) async {
    final generation = _generation;
    _fetching = (uid: item.uid, fetch: null);
    Duration? again = Duration.zero;
    try {
      final extra = SharedScores.partFile(item.extra);
      await _fetchFile(item, item.extra, item.extraSize, extra);
      final pdf = SharedScores.pdfFile(item.pdf);
      if (!pdf.existsSync()) {
        final part = SharedScores.partFile(item.pdf);
        await _fetchFile(item, item.pdf, item.pdfSize, part);
        await part.rename(pdf.path);
      }
      if (generation != _generation) return;
      final j = jsonDecode(await extra.readAsString()) as Map;
      await extra.delete();
      if (generation != _generation) return;
      final session =
          _sharedSession ??
          store.begin(sessionId!, leader: leaderName ?? '', keep: mayKeep);
      Map<String, Object?> part(String k) =>
          ((j[k] as Map?) ?? const {}).cast();
      store.add(
        session,
        uid: item.uid,
        key: item.key,
        hash: item.pdf,
        extraHash: item.extra,
        meta: part('score'),
        ink: part('ink'),
        marks: part('marks'),
      );
    } on FetchException catch (e) {
      again = timing.retry;
      switch (e.why) {
        case FetchFailure.refused:
          _hopeless.add(item.uid);
        case FetchFailure.damaged:
          final n = _damaged[item.pdf] = (_damaged[item.pdf] ?? 0) + 1;
          if (n >= 3) _hopeless.add(item.uid);
        case FetchFailure.busy || FetchFailure.broken:
          break;
      }
    } on FileSystemException catch (e) {
      debugPrint('Could not save a shared score: $e');
      if (isFull(e)) {
        again = null;
        if (generation == _generation) _outOfSpace(item);
      } else {
        again = timing.retry;
        final n = _damaged[item.pdf] = (_damaged[item.pdf] ?? 0) + 1;
        if (n >= 3) _hopeless.add(item.uid);
      }
    } on Object catch (e) {
      debugPrint('Could not take in a shared score: $e');
      _hopeless.add(item.uid);
    }
    if (generation != _generation) return;
    final stopped = _stoppedForOther;
    _stoppedForOther = false;
    _fetching = null;
    _tellProgress();
    _notify();
    if (state case final st? when st.uid == item.uid) onLeaderMoved?.call(st);
    if (again == null) return;
    if (again > Duration.zero && !stopped) {
      await Future<void>.delayed(again);
      if (generation != _generation) return;
    }
    // Started by something else meanwhile.
    if (_fetching == null) _pump();
  }

  Future<void> _fetchFile(
    IncomingScore item,
    String hash,
    int size,
    File part,
  ) async {
    final spot = _way?.spots.firstOrNull;
    if (spot == null) throw const FetchException(FetchFailure.broken);
    final fetch = FileFetch(
      spot: spot,
      token: _token,
      hash: hash,
      size: size,
      part: part,
      connect: timing.connect,
      quiet: timing.lost,
    );
    _fetching = (uid: item.uid, fetch: fetch);
    // The leader moved to another score before this one was begun.
    if (state?.uid != item.uid && _offered.any((o) => o.uid == state?.uid)) {
      final now = _items[state!.uid];
      if (now != null && !_has(now) && !_hopeless.contains(now.uid)) {
        _stoppedForOther = true;
        throw const FetchException(FetchFailure.broken);
      }
    }
    await fetch.run();
  }

  /// A score couldn't be written. What was written of it goes, to give the
  /// room back, and after a while it's tried again: the player may have
  /// made some.
  void _outOfSpace(IncomingScore item) {
    for (final hash in [item.pdf, item.extra]) {
      try {
        final part = SharedScores.partFile(hash);
        if (part.existsSync()) part.deleteSync();
      } on FileSystemException {
        // Goes with the next start.
      }
    }
    noSpace = true;
    final generation = _generation;
    unawaited(
      Future<void>.delayed(timing.spaceAgain).then((_) {
        if (generation != _generation) return;
        noSpace = false;
        _pump();
        _notify();
      }),
    );
  }

  /// Tells the leader how far this device is.
  void _tellProgress() {
    final (ready, total) = received;
    _leader?.send({
      't': EnsembleMsg.progress,
      'ready': ready,
      'total': total,
      if (noSpace) 'full': true,
    });
  }
}
