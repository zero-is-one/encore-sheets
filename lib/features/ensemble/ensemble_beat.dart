part of 'ensemble_session.dart';

/// Noticing a connection that died without a word (Wi-Fi gone, a tablet
/// asleep): both sides send a ping every [EnsembleTiming.ping], and one
/// that has heard nothing for [EnsembleTiming.lost] takes the other for
/// gone. A long message still coming in counts as hearing.
///
/// An app in the background may be stopped altogether: its timers stand
/// still, so a beat that comes far too late means it was this side that
/// was away. The others then get a moment to be heard again, and a leader
/// makes sure it can still be reached.
extension EnsembleBeat on Ensemble {
  void _startBeats() {
    _beats?.cancel();
    _lastBeat = DateTime.now();
    _beats = Timer.periodic(timing.ping, (_) => _beat());
  }

  /// The app is in front again: looks at once instead of at the next beat.
  void resumed() {
    if (role == EnsembleRole.none) return;
    _beat();
    _way?.hurry();
  }

  void _beat() {
    final now = DateTime.now();
    final slept = now.difference(_lastBeat) > timing.ping * 2.5;
    _lastBeat = now;
    const ping = {'t': EnsembleMsg.ping};
    // After a sleep: half the usual time to be heard.
    final grace = now.subtract(timing.lost * 0.5);
    bool silent(EnsembleLink l) {
      // (Not ahead of the clock either, if that was set back.)
      if (l.heard.isAfter(now)) l.heard = now;
      if (slept && l.heard.isBefore(grace)) l.heard = grace;
      return now.difference(l.heard) >= timing.lost;
    }

    if (_leader case final l?) {
      if (leaderVersion >= 2 && silent(l)) {
        l.close();
        _leaderLost(l);
      } else {
        l.send(ping);
      }
    }
    for (final p in [..._followers]) {
      if (!p.greeted) {
        // Connected and never said hello.
        if (now.difference(p.since) > timing.lost * 2) _dropFollower(p);
      } else if (p.connected) {
        p.beats && silent(p.link) ? _closedBy(p) : p.link.send(ping);
      }
    }
    if (slept && role == EnsembleRole.lead) unawaited(_reopen());
  }

  /// Leading again after the system stopped the app: iOS takes away the
  /// port of an app in the background, so it's opened again (the same one
  /// if it can be, as followers look there first), and the session is
  /// announced again.
  Future<void> _reopen() async {
    final server = _server;
    if (server == null) return;
    final generation = _generation;
    var alive = false;
    try {
      final s = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
        timeout: timing.connect,
      );
      s.destroy();
      alive = true;
    } on Object {
      // Taken away.
    }
    if (generation != _generation) return;
    if (!alive) {
      final port = server.port;
      _server = null;
      try {
        await server.close();
      } on Object {
        // It's gone already.
      }
      ServerSocket? again;
      for (final p in [port, 0]) {
        try {
          again = await ServerSocket.bind(InternetAddress.anyIPv4, p);
          break;
        } on SocketException {
          // Taken: any other port.
        }
      }
      if (again == null) return;
      if (generation != _generation) return unawaited(again.close());
      _serve(again);
    }
    final stop = _stopAnnouncing;
    _stopAnnouncing = null;
    await stop?.call();
    if (generation != _generation) return;
    await _announce();
    _notify();
  }
}
