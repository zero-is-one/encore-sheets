part of 'ensemble_session.dart';

/// Leading: taking followers in, telling them where this device is, and
/// the remote control.
extension EnsembleLead on Ensemble {
  static String _newCode() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return [for (var i = 0; i < 4; i++) letters[r.nextInt(letters.length)]]
        .join();
  }

  /// Starts leading under a new code; from the remote control with
  /// [asRemote].
  /// [reads] is what everyone reads ([EnsembleReads]): with the leader's
  /// scores, their ink goes along unless [markings] is off. [keep] lets
  /// players keep what they're sent when the session ends.
  Future<void> lead({
    bool asRemote = false,
    EnsembleReads reads = EnsembleReads.own,
    bool markings = true,
    bool keep = false,
  }) async {
    await leave();
    _farewell?.close();
    final generation = _generation;
    final c = _newCode();
    final server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    if (generation != _generation) return unawaited(server.close());
    _serve(server);
    code = c;
    role = EnsembleRole.lead;
    remote = asRemote;
    sessionId = newUid();
    this.reads = asRemote ? EnsembleReads.own : reads;
    sendsMarkings = markings;
    mayKeep = keep;
    _startBeats();
    await _announce();
    _notify();
  }

  Future<void> _announce() async {
    final c = code;
    final p = _server?.port;
    if (c == null || p == null) return;
    final generation = _generation;
    final stop = await finder.announce(
      code: c,
      tcpPort: p,
      name: DeviceName.current,
    );
    // Ended meanwhile.
    if (generation != _generation) return unawaited(stop());
    _stopAnnouncing = stop;
  }

  /// What the QR code holds: the code, and where to connect directly.
  Future<EnsembleInvite> invite() async => EnsembleInvite(
    code ?? '····',
    addresses: await lanAddresses(),
    port: port,
  );

  void _serve(ServerSocket server) {
    _server = server..listen((s) => _accept(server, s), onError: (Object _) {});
  }

  void _accept(ServerSocket server, Socket s) {
    if (!identical(server, _server)) {
      _farewell?.answer(s);
      return;
    }
    late final EnsemblePeer peer;
    late final EnsembleLink link;
    link = EnsembleLink(
      s,
      onMessage: (m) => _heardFollower(peer, m),
      onClosed: () => _closedBy(peer),
    );
    peer = EnsemblePeer(link);
    _followers.add(peer);
  }

  void _greet(EnsemblePeer p, Map<Object?, Object?> m) {
    final version = EnsembleVersion.of(m);
    final given = m['code'];
    // A version before the oldest sends no code: it needs an update
    // ([EnsembleVersion.fits]).
    if (version >= EnsembleVersion.oldest &&
        (given is! String || given.toUpperCase() != code)) {
      // Slowly, so codes can't be tried one after the other.
      unawaited(
        Future<void>.delayed(timing.retry)
            .then((_) => _refuse(p, EnsembleRefusal.code)),
      );
      return;
    }
    if (!EnsembleVersion.fits(m)) {
      return _refuse(p, EnsembleRefusal.update);
    }
    final id = m['id'] as String? ?? '';
    final name = m['name'] as String? ?? 'Device';
    final link = p.link;
    var peer = p;
    // Back again: the follower it was, over its new connection. The old
    // one may not have noticed yet that it's dead.
    final was = id.isEmpty
        ? null
        : _followers
              .where((o) => o != p && o.greeted && o.id == id)
              .firstOrNull;
    if (was != null) {
      _followers.remove(p);
      was.link.close();
      peer = was
        ..link = link
        ..mirrored = null;
      link
        ..onMessage = ((m) => _heardFollower(was, m))
        ..onClosed = () => _closedBy(was);
    }
    final s = peer.status;
    peer
      ..greeted = true
      ..connected = true
      ..id = id
      ..version = version
      ..token = peer.token.isEmpty ? newUid() : peer.token
      ..status = was == null ? PeerStatus(name: name) : s.named(name);
    link.send({
      't': EnsembleMsg.welcome,
      'name': DeviceName.current,
      ...EnsembleVersion.json,
      'session': ?sessionId,
      'reads': reads.name,
      'remote': remote,
      'keep': mayKeep,
      'token': peer.token,
    });
    peer.told.clear();
    _offerTo(peer);
    if (peer.beats) unawaited(_prepare());
    if (state case final st?) link.send(_stateJson(st));
    if (was != null && peer.watched) {
      link.send({'t': EnsembleMsg.watch, 'on': true});
    }
    if (_listing) link.send({'t': EnsembleMsg.libraryQuery});
  }

  void _refuse(EnsemblePeer p, EnsembleRefusal why) {
    _followers.remove(p);
    unawaited(
      p.link.finish({
        't': EnsembleMsg.refused,
        'why': why.name,
        ...EnsembleVersion.json,
      }, within: timing.goodbye),
    );
  }

  void _heardFollower(EnsemblePeer p, Map<Object?, Object?> m) {
    if (m['t'] == EnsembleMsg.file && !p.greeted) {
      // Not a player: one fetching a file over a connection of its own.
      if (_followers.remove(p)) unawaited(_serveFile(p.link, m));
      return;
    }
    if (m['t'] == EnsembleMsg.hello) {
      if (p.greeted) return;
      _greet(p, m);
      return _notify();
    }
    // Nothing else counts before a hello with the code.
    if (!p.greeted) return;
    switch (m['t']) {
      case EnsembleMsg.bye:
        _dropFollower(p);
        return;
      case EnsembleMsg.status:
        final wasSpread = p.status.spread;
        p.status = PeerStatus.fromJson(p.name, m);
        if (p.status.spread && !wasSpread) p.mirrored = null;
        if (p.status.spread) unawaited(_mirrorTo(p));
      case EnsembleMsg.library:
        p.library = [
          for (final x in (m['scores'] as List?) ?? const [])
            if (x is Map) LibraryEntry.fromJson(x),
        ];
      case EnsembleMsg.need:
        p.wants = (
          uid: m['uid'] as String? ?? '',
          title: m['title'] as String? ?? '',
        );
        onCopyWanted?.call(p.name, p.wants!.title);
      case EnsembleMsg.want:
        return _wanted(p, m['uid'] as String? ?? '');
      case EnsembleMsg.progress:
        p
          ..ready = (m['ready'] as num?)?.toInt() ?? 0
          ..full = m['full'] == true;
      case EnsembleMsg.frame:
        if (!p.watched) return;
        p.frame = base64Decode(m['png'] as String? ?? '');
      case EnsembleMsg.turn:
        // Only the other page of a spread turns this device's.
        if (!p.status.spread) return;
        final action = m['action'];
        onFollowerTurn?.call(
          (m['dir'] as num?)?.toInt() ?? 1,
          action is String ? action : null,
        );
        return;
      case EnsembleMsg.tap:
        if (!p.status.spread) return;
        onFollowerTap?.call(
          (m['page'] as num?)?.toInt() ?? 0,
          Offset(
            (m['x'] as num?)?.toDouble() ?? 0,
            (m['y'] as num?)?.toDouble() ?? 0,
          ),
        );
        return;
      default:
        return;
    }
    _notify();
  }

  /// [p]'s connection went without a word: it stays listed and may come
  /// back. An older version can't say who it is, so it's simply gone.
  void _closedBy(EnsemblePeer p) {
    p.link.close();
    _stopFilesTo(p);
    if (!p.greeted || p.id.isEmpty) return _dropFollower(p);
    if (!p.connected) return;
    p
      ..connected = false
      ..frame = null;
    _notify();
  }

  static void _stopFilesTo(EnsemblePeer p) {
    for (final stop in [...p.sendingFiles]) {
      stop();
    }
  }

  void _dropFollower(EnsemblePeer p) {
    if (!_followers.remove(p)) return;
    p.link.close();
    _stopFilesTo(p);
    _notify();
  }

  /// Leading from a reader: tells the followers the score and page now
  /// showing, and draws the other half of the spread for spread
  /// followers.
  void publish(EnsembleState st) {
    if (role != EnsembleRole.lead || remote) return;
    if (state == st) return;
    _share(st);
  }

  void _share(EnsembleState st) {
    state = st;
    for (final p in connectedPeers) {
      p.link.send(_stateJson(st));
      if (p.status.spread) unawaited(_mirrorTo(p));
    }
  }

  /// The reader's ink or marks changed on the pages spread followers
  /// show: draws them again.
  void redrawMirrors() {
    for (final p in connectedPeers) {
      p.mirrored = null;
      if (p.status.spread) unawaited(_mirrorTo(p));
    }
  }

  Future<void> _mirrorTo(EnsemblePeer p) async {
    final st = state;
    final draw = drawPage;
    if (st == null || draw == null || remote) return;
    final page = st.page + (p.status.right ? 1 : -1);
    final key = (uid: st.uid, page: page);
    if (p.mirrored == key) return;
    p.mirrored = key;
    // Past the score's ends the reader may draw a setlist's neighbouring
    // piece there, or nothing.
    final frame = await draw(page);
    // Moved on while drawing: the next one is on its way.
    if (state != st || !_followers.contains(p)) return;
    p.link.send(
      frame?.toJson() ?? {'t': EnsembleMsg.mirror, 'page': page, 'png': ''},
    );
  }

  /// Remote control: a command for every follower.
  void command(RemoteCommand c, {int? page}) {
    if (role != EnsembleRole.lead) return;
    for (final p in connectedPeers) {
      p.link.send({'t': EnsembleMsg.command, 'c': c.name, 'page': ?page});
    }
  }

  /// Remote control: every follower opens [e] (on its first page).
  void openScore(LibraryEntry e) {
    if (role != EnsembleRole.lead) return;
    _opened++;
    _share((title: e.title, uid: e.uid, page: 0));
    _notify();
  }

  /// Remote control: asks every follower for its library again, and those
  /// that join from now on, until [doneWithLibraries].
  void askLibraries() {
    _listing = role == EnsembleRole.lead;
    for (final p in connectedPeers) {
      p.library = null;
      p.link.send({'t': EnsembleMsg.libraryQuery});
    }
    _notify();
  }

  /// The list of scores is closed.
  void doneWithLibraries() => _listing = false;

  /// The scores every follower has, once they've all answered; null while
  /// some haven't. One that's reconnecting isn't waited for.
  List<LibraryEntry>? get sharedLibrary {
    final ps = [
      for (final p in peers)
        if (p.connected || p.library != null) p,
    ];
    if (ps.any((p) => p.library == null)) return null;
    return sharedEntries([for (final p in ps) p.library!]);
  }

  /// Starts or stops [p] sending its screen.
  void watch(EnsemblePeer p, {required bool on}) {
    p
      ..watched = on
      ..frame = on ? p.frame : null;
    p.link.send({'t': EnsembleMsg.watch, 'on': on});
    _notify();
  }

  /// Ends the session for everyone. Followers that can't be reached now
  /// are told when they come back ([_Farewell]).
  List<Future<void>> _endForAll() {
    final away = peers.any((p) => !p.connected);
    final end = {'t': EnsembleMsg.end};
    final goodbyes = [
      for (final p in _followers)
        if (p.greeted && p.connected)
          p.link.finish(end, within: timing.goodbye)
        else
          Future<void>.sync(p.link.close),
    ];
    _followers
      ..forEach(_stopFilesTo)
      ..clear();
    if (_stopAnnouncing case final stop?) unawaited(stop());
    _stopAnnouncing = null;
    final server = _server;
    _server = null;
    if (server == null) return goodbyes;
    if (away) {
      _farewell = _Farewell(server, timing, () => _farewell = null);
      return goodbyes;
    }
    return [...goodbyes, server.close()];
  }
}

/// After a session ended with followers out of reach: keeps its port for a
/// while, only to tell those who come back that it's over.
class _Farewell {
  _Farewell(this._server, EnsembleTiming timing, this._onClosed) {
    _timer = Timer(timing.remember, close);
    _within = timing.goodbye;
  }

  final ServerSocket _server;
  final VoidCallback _onClosed;
  late final Timer _timer;
  late final Duration _within;

  /// Whoever comes in is told, once it has said hello.
  void answer(Socket s) {
    late final EnsembleLink link;
    link = EnsembleLink(
      s,
      onMessage: (_) => unawaited(
        link.finish({
          't': EnsembleMsg.refused,
          'why': EnsembleRefusal.ended.name,
          ...EnsembleVersion.json,
        }, within: _within),
      ),
      onClosed: () {},
    );
  }

  void close() {
    _timer.cancel();
    unawaited(_server.close());
    _onClosed();
  }
}
