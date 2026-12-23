part of 'ensemble_session.dart';

/// Leading: sending players the scores.
///
/// In [EnsembleReads.leaders] every player is offered the score being
/// played and the rest of its setlist, the next ones first; in
/// [EnsembleReads.own] only what a player was given ([sendCopy], or Read
/// leader's). An offer lists the scores, and each is then described
/// (`item`) once its PDF has been fingerprinted. Players fetch the files
/// themselves over connections of their own ([FileFetch]), so page turns
/// never wait behind one: only those in the session can (each has a token
/// from its welcome), and only files they were offered.
extension EnsembleShare on Ensemble {
  /// Files going out at once, to all players together.
  static const _atOnce = 4;

  /// Leading from a reader: the score it shows, read from [setlist] (its
  /// scores in order) if it is.
  void share(Score current, [List<Score> setlist = const []]) {
    if (role != EnsembleRole.lead || remote) return;
    final at = setlist.indexWhere((s) => s.id == current.id);
    final order = at < 0
        ? [current]
        : [...setlist.skip(at), ...setlist.take(at)];
    final seen = <String>{};
    final playing = [
      for (final s in order)
        // What another leader shared isn't this one's to pass on.
        if (!SharedScores.has(s) && !Library.isMissing(s) && seen.add(s.uid)) s,
    ];
    final now = (current.id, documentVersion(current));
    if (now != _keyed) {
      _keyed = now;
      unawaited(_readKey(current));
    }
    _playing = playing;
    final next = [for (final s in playing) (s.uid, documentVersion(s))];
    if (listEquals(next, _playingAs)) return;
    _playingAs = next;
    for (final p in peers) {
      if (reads != EnsembleReads.leaders) {
        // Those given one of these read its new pages too.
        final given = playing.where((s) => p.granted.containsKey(s.uid));
        if (given.isEmpty) continue;
        p.granted.addAll({for (final s in given) s.uid: s});
      }
      _offerTo(p);
    }
    unawaited(_prepare());
  }

  /// Finds out which PDF the score being played is, and tells the players:
  /// those with the same one follow its pages.
  Future<void> _readKey(Score s) async {
    final generation = _generation;
    final key = await PdfKey.of(s) ?? '-';
    if (generation != _generation || _keys[s.uid] == key) return;
    _keys[s.uid] = key;
    final st = state;
    if (st == null || st.uid != s.uid) return;
    for (final p in connectedPeers) {
      if (p.beats) p.link.send(_stateJson(st));
    }
  }

  /// [st] as sent: with its PDF's key, empty until it's known (none from
  /// the remote control, which has no score).
  Map<String, Object?> _stateJson(EnsembleState st) => {
    ...stateToJson(st),
    if (remote) 'opened': _opened else 'pdf': _keys[st.uid] ?? '',
  };

  List<Score> _scoresFor(EnsemblePeer p) => [
    for (final s
        in reads == EnsembleReads.leaders ? _playing : p.granted.values)
      if (!_unreadable.contains(s.uid)) s,
  ];

  void _offerTo(EnsemblePeer p) {
    if (!p.beats || !p.connected) return;
    final scores = _scoresFor(p);
    if (scores.isEmpty && p.total == 0) return;
    p.link.send({
      't': EnsembleMsg.offer,
      'scores': [
        for (final s in scores) {'uid': s.uid, 'title': s.title},
      ],
    });
    p.total = scores.length;
    _describeTo(p);
  }

  /// Sends [p] what's ready of what it was offered, once each.
  void _describeTo(EnsemblePeer p) {
    for (final s in _scoresFor(p)) {
      final o = _outgoing[s.uid]?.score;
      if (o == null || p.told[s.uid] == o) continue;
      p.told[s.uid] = o;
      p.files[o.pdf.hash] = o.pdf;
      p.files[o.extra.hash] = o.extra;
      p.link.send({'t': EnsembleMsg.item, ...o.toJson()});
    }
  }

  /// Makes ready what players were offered, one score at a time in the
  /// order it's wanted.
  Future<void> _prepare() async {
    if (_preparing) return;
    _preparing = true;
    final generation = _generation;
    try {
      while (generation == _generation) {
        final wanted = {
          for (final p in connectedPeers)
            if (p.beats)
              for (final s in _scoresFor(p)) s.uid: s,
        }.values;
        final next = wanted
            .where((s) => _outgoing[s.uid]?.version != documentVersion(s))
            .firstOrNull;
        if (next == null) break;
        final version = documentVersion(next);
        OutgoingScore? made;
        try {
          made = await OutgoingScore.of(next, markings: sendsMarkings);
        } on Object catch (e) {
          debugPrint('Could not share "${next.title}": $e');
        }
        if (generation != _generation) return;
        if (made == null) {
          // Left out, so players aren't kept waiting for it.
          _unreadable.add(next.uid);
        } else {
          _outgoing[next.uid] = (version: version, score: made);
        }
        for (final p in connectedPeers) {
          made == null ? _offerTo(p) : _describeTo(p);
        }
      }
    } finally {
      if (generation == _generation) _preparing = false;
    }
  }

  /// Gives [p] a copy of [s] for the session.
  void _grant(EnsemblePeer p, Score s) {
    p.granted[s.uid] = s;
    _offerTo(p);
    unawaited(_prepare());
  }

  /// Sends [p] the score it asked for. False if this library doesn't have
  /// it, or if the player's older version would keep it for good when
  /// that isn't allowed.
  Future<bool> sendCopy(EnsemblePeer p) async {
    final want = p.wants;
    if (want == null || p.sending) return false;
    final s = Ensemble._scoreFor(want.uid, want.title);
    if (s == null) return false;
    if (p.beats) {
      p.wants = null;
      _grant(p, s);
      _notify();
      return true;
    }
    if (!mayKeep) return false;
    p.sending = true;
    _notify();
    try {
      final bytes = await scorePackage(s);
      return p.link.send({
        't': EnsembleMsg.copy,
        'uid': s.uid,
        'title': s.title,
        'data': base64Encode(bytes),
      });
    } finally {
      p
        ..sending = false
        ..wants = null;
      _notify();
    }
  }

  /// Read leader's: the player wants the score being played now.
  void _wanted(EnsemblePeer p, String uid) {
    final s = _playing.where((s) => s.uid == uid).firstOrNull;
    if (s == null || uid != state?.uid) return;
    _grant(p, s);
  }

  /// A connection that asks for a file instead of saying hello.
  Future<void> _serveFile(EnsembleLink link, Map<Object?, Object?> m) async {
    final gone = Completer<void>();
    link.onClosed = gone.complete;
    final token = m['token'];
    final p = token is! String || token.isEmpty
        ? null
        : connectedPeers.where((p) => p.token == token).firstOrNull;
    final file = p?.files[m['h']];
    final from = (m['from'] as num?)?.toInt() ?? 0;
    if (p == null || file == null || from < 0 || from > file.size) {
      return link.finish({'t': 'none'}, within: timing.goodbye);
    }
    if (_sendingFiles >= _atOnce) {
      return link.finish({'t': 'busy'}, within: timing.goodbye);
    }
    _sendingFiles++;
    void stop() {
      if (!gone.isCompleted) gone.complete();
    }

    p.sendingFiles.add(stop);
    try {
      link.send({'t': EnsembleMsg.file, 'n': file.size, 'from': from});
      await Future.any([link.socket.addStream(file.read(from)), gone.future]);
      if (!gone.isCompleted) {
        await Future.any([link.socket.flush(), gone.future]);
        // The player closes once it has it all.
        await gone.future.timeout(timing.lost, onTimeout: () {});
      }
    } on Object {
      // The player went; it asks again when it's back.
    } finally {
      _sendingFiles--;
      p.sendingFiles.remove(stop);
      link.close();
    }
  }
}
