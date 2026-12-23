part of 'ensemble_session.dart';

/// Following: joining, coming back after a lost connection, what the
/// leader sends, and what this device tells it back.
extension EnsembleFollow on Ensemble {
  /// Joins the session led under [joinCode]: straight at the addresses a
  /// QR code gave, else (or if nobody answers there) by looking for the
  /// code on the network for a few seconds.
  Future<EnsembleJoin> join(
    String joinCode, {
    List<String> addresses = const [],
    int? port,
  }) async {
    await leave();
    final way = _way = _Way(
      code: joinCode.toUpperCase(),
      spots: [
        if (port != null)
          for (final a in addresses) (address: a, port: port),
      ],
    );
    final answer = await _arrive(way);
    // Left, or joined another, meanwhile.
    if (!identical(_way, way)) return EnsembleJoin.notFound;
    if (answer == _Answer.welcome) return EnsembleJoin.joined;
    _way = null;
    return answer == _Answer.update
        ? EnsembleJoin.update
        : EnsembleJoin.notFound;
  }

  /// Looks for the leader once: where it was last, the QR code's
  /// addresses, then the network.
  Future<_Answer> _arrive(_Way way) async {
    final direct = await _firstOpen(way.spots);
    if (direct != null) {
      final (socket, spot) = direct;
      final answer = await _hello(way, socket, spot);
      if (answer != _Answer.none) return answer;
    }
    var best = _Answer.none;
    if (way.stopped) return best;
    await for (final spot in finder.find(way.code, within: timing.search)) {
      if (way.stopped) break;
      final open = await _firstOpen([spot]);
      if (open == null) continue;
      final answer = await _hello(way, open.$1, spot);
      if (answer == _Answer.welcome || answer == _Answer.ended) return answer;
      if (answer == _Answer.update) best = answer;
    }
    return best;
  }

  /// The first of [spots] that takes a connection (tried together: only
  /// one of a leader's addresses may be on this network).
  Future<(Socket, EnsembleSpot)?> _firstOpen(List<EnsembleSpot> spots) {
    if (spots.isEmpty) return Future.value();
    final first = Completer<(Socket, EnsembleSpot)?>();
    var left = spots.length;
    for (final spot in spots) {
      unawaited(
        Socket.connect(spot.address, spot.port, timeout: timing.connect).then(
          (s) => first.isCompleted ? s.destroy() : first.complete((s, spot)),
          onError: (Object _) {
            if (--left == 0 && !first.isCompleted) first.complete(null);
          },
        ),
      );
    }
    return first.future;
  }

  /// Says hello over [socket]. Welcomed, this device follows there.
  Future<_Answer> _hello(_Way way, Socket socket, EnsembleSpot spot) async {
    if (way.stopped) {
      socket.destroy();
      return _Answer.none;
    }
    final answer = Completer<_Answer>();
    late final EnsembleLink link;
    void got(_Answer a) {
      if (!answer.isCompleted) answer.complete(a);
    }

    link = EnsembleLink(
      socket,
      onClosed: () => got(_Answer.none),
      onMessage: (m) {
        switch (m['t']) {
          case EnsembleMsg.welcome:
            if (way.stopped || answer.isCompleted) return link.close();
            if (!EnsembleVersion.fits(m)) return got(_Answer.update);
            _welcomed(way, link, spot, m);
            got(_Answer.welcome);
          case EnsembleMsg.refused:
            got(switch (EnsembleRefusal.of(m)) {
              EnsembleRefusal.code => _Answer.none,
              EnsembleRefusal.update => _Answer.update,
              EnsembleRefusal.ended => _Answer.ended,
            });
        }
      },
    );
    link.send({
      't': EnsembleMsg.hello,
      'name': DeviceName.current,
      'id': _myId,
      'code': way.code,
      ...EnsembleVersion.json,
    });
    final a = await answer.future.timeout(
      timing.welcome,
      onTimeout: () => _Answer.none,
    );
    if (a != _Answer.welcome) link.close();
    return a;
  }

  void _welcomed(
    _Way way,
    EnsembleLink link,
    EnsembleSpot spot,
    Map<Object?, Object?> m,
  ) {
    _leader = link
      ..onMessage = _heard
      ..onClosed = () => _leaderLost(link);
    way.arrivedAt(spot);
    code = way.code;
    role = EnsembleRole.follow;
    connection = EnsembleConnection.connected;
    leaderName = m['name'] as String? ?? spot.address;
    leaderVersion = EnsembleVersion.of(m);
    leaderRemote = m['remote'] == true;
    sessionId = m['session'] as String?;
    reads = EnsembleReads.values.asNameMap()[m['reads']] ?? EnsembleReads.own;
    mayKeep = m['keep'] == true;
    _token = m['token'] as String? ?? '';
    if (sessionId case final id? when store.session(id) != null) {
      // What it shared before the connection (or the app) went is used.
      store.begin(id, leader: leaderName!, keep: mayKeep);
    }
    if (_lastStatus case final st?) link.send(st.toJson());
    _startBeats();
    _notify();
  }

  /// The connection to the leader went without its saying so: back in as
  /// soon as it can be reached. The leader then sends where it is, and
  /// this device goes there as on any other move.
  void _leaderLost(EnsembleLink link) {
    final way = _way;
    if (!identical(_leader, link) || way == null) return;
    _leader = null;
    _stopFrames();
    connection = EnsembleConnection.reconnecting;
    _notify();
    unawaited(_comeBack(way));
  }

  Future<void> _comeBack(_Way way) async {
    final tell = Timer(timing.tellLost, () {
      if (way.stopped || !away) return;
      connection = EnsembleConnection.lost;
      _notify();
    });
    var wait = timing.retry;
    while (!way.stopped) {
      _Answer answer;
      try {
        answer = await _arrive(way);
      } on Object {
        answer = _Answer.none;
      }
      if (way.stopped || answer == _Answer.welcome) break;
      if (answer == _Answer.ended) {
        _endedByLeader();
        break;
      }
      await way.rest(wait);
      wait *= 2;
      if (wait > timing.retryMax) wait = timing.retryMax;
    }
    tell.cancel();
  }

  /// The leader ended the session.
  void _endedByLeader() {
    if (role != EnsembleRole.follow) return;
    _leader?.close();
    _leader = null;
    final quiet = _sharedSession == null;
    final leader = leaderName ?? '';
    unawaited(_stop(left: false));
    if (quiet) onEnded?.call(leader);
  }

  void _heard(Map<Object?, Object?> m) {
    switch (m['t']) {
      case EnsembleMsg.end:
        return _endedByLeader();
      case EnsembleMsg.state:
        final st = stateFromJson(m);
        final opened = (m['opened'] as num?)?.toInt() ?? 0;
        final again = st == state && opened == _opened;
        _opened = opened;
        if (st.uid != state?.uid) _asked.clear();
        state = st;
        if (!again) beenOnLeaders = false;
        _leaderPdf = m['pdf'] as String? ?? '';
        _pump();
        // The remote control's says only which score was opened: heard again
        // after a lost connection, it isn't a move back to its first page.
        if (!again || !leaderRemote) onLeaderMoved?.call(st);
      case EnsembleMsg.offer:
        _heardOffer(m);
      case EnsembleMsg.item:
        return _heardItem(m);
      case EnsembleMsg.command:
        final c = RemoteCommand.values.asNameMap()[m['c']];
        if (c != null) onCommand?.call(c, (m['page'] as num?)?.toInt());
        return;
      case EnsembleMsg.watch:
        m['on'] == true ? _startFrames() : _stopFrames();
        return;
      case EnsembleMsg.libraryQuery:
        _leader?.send({
          't': EnsembleMsg.library,
          'scores': [
            for (final s in Library.shared.visibleScores) _entryOf(s).toJson(),
          ],
        });
        return;
      case EnsembleMsg.copy:
        // Goes in the library for good: only when asked for, and only from
        // an older version, which can't share it for the session.
        if (!_copyAsked || leaderVersion >= 2) return;
        _copyAsked = false;
        unawaited(_importCopy(m['data'] as String? ?? ''));
        return;
      case EnsembleMsg.mirror:
        final png = m['png'] as String? ?? '';
        mirror = png.isEmpty ? null : MirrorFrame.fromJson(m);
      default:
        return;
    }
    _notify();
  }

  static LibraryEntry _entryOf(Score s) => LibraryEntry(
    uid: s.uid,
    title: s.title,
    composer: s.composer,
    genre: s.era,
    tags: s.tags,
  );

  /// Following: where this device is and how it's held (sent when it
  /// changes).
  void report(PeerStatus status) {
    final st = PeerStatus(
      name: DeviceName.current,
      portrait: status.portrait,
      title: status.title,
      uid: status.uid,
      page: status.page,
      pages: status.pages,
      halfTurns: status.halfTurns,
      spread: spread,
      right: rightPage,
      different: status.different,
    );
    if (_lastStatus?.toJson().toString() == st.toJson().toString()) return;
    _lastStatus = st;
    _leader?.send(st.toJson());
  }

  /// The spread choice changed: tells the leader at once.
  void reportSpread() {
    final last = _lastStatus ?? PeerStatus(name: DeviceName.current);
    _lastStatus = null;
    if (!spread) mirror = null;
    report(last);
    _notify();
  }

  /// Following without the leader's score: asks for a copy.
  void askForCopy() {
    final st = state;
    if (st == null) return;
    _copyAsked = true;
    _leader?.send({'t': EnsembleMsg.need, 'uid': st.uid, 'title': st.title});
  }

  Future<void> _importCopy(String data) async {
    if (data.isEmpty) return;
    try {
      await importPackage(base64Decode(data));
    } on Object {
      return;
    }
    // Now it's here: open it as if the leader had just moved.
    if (state case final st?) onLeaderMoved?.call(st);
    _notify();
  }

  /// Spread: this device's page was turned (or swiped) by [dir]. False
  /// while the leader can't be reached.
  bool turnSpread(int dir, {String? action}) =>
      _leader?.send({'t': EnsembleMsg.turn, 'dir': dir, 'action': ?action}) ??
      false;

  /// Spread: a tap on the mirrored page at [at] (page fractions), for a
  /// link or button there.
  void tapSpread(int page, Offset at) => _leader?.send({
    't': EnsembleMsg.tap,
    'page': page,
    'x': at.dx,
    'y': at.dy,
  });
}

/// What came of saying hello somewhere.
enum _Answer { welcome, none, update, ended }

/// The way to the leader of one session: its code and where it may be,
/// the place it was last reached at first. Kept until this device leaves
/// or the session ends ([stop]).
class _Way {
  _Way({required this.code, required List<EnsembleSpot> spots})
    : spots = [...spots];

  final String code;
  final List<EnsembleSpot> spots;
  bool stopped = false;
  Completer<void>? _resting;

  void arrivedAt(EnsembleSpot spot) {
    spots
      ..remove(spot)
      ..insert(0, spot);
    // Places it was found at long ago needn't all be tried.
    if (spots.length > 6) spots.removeLast();
  }

  /// Waits [d] before the next try, or until [hurry].
  Future<void> rest(Duration d) async {
    final c = _resting = Completer<void>();
    final t = Timer(d, hurry);
    await c.future;
    t.cancel();
  }

  void hurry() {
    if (_resting case final c? when !c.isCompleted) c.complete();
  }

  void stop() {
    stopped = true;
    hurry();
  }
}
