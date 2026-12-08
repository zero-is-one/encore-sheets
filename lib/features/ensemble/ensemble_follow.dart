part of 'ensemble_session.dart';

/// Following: joining, what the leader sends, and what this device tells
/// it back.
extension EnsembleFollow on Ensemble {
  /// Joins the session led under [joinCode]: looks for it on the network
  /// for a few seconds. False if no leader answered.
  Future<bool> join(String joinCode) async {
    await leave();
    final c = joinCode.toUpperCase();
    final found = await LanBeacon.find(
      port: Ensemble.discoveryPort,
      prefix: 'ENCORE',
      code: c,
    );
    final port = int.tryParse(found?.$2 ?? '');
    if (found == null || port == null) return false;
    final address = found.$1;
    // Kept in the link, and destroyed by leave().
    // ignore: close_sinks
    final s = await Socket.connect(
      address,
      port,
      timeout: const Duration(seconds: 5),
    );
    final link = EnsembleLink(s, onMessage: _heard, onClosed: _leaderGone);
    _leader = link;
    link.send({'t': EnsembleMsg.hello, 'name': DeviceName.current});
    if (_lastStatus case final st?) link.send(st.toJson());
    code = c;
    role = EnsembleRole.follow;
    leaderName = address.address;
    _notify();
    return true;
  }

  void _heard(Map<Object?, Object?> m) {
    switch (m['t']) {
      case EnsembleMsg.welcome:
        // The leader's name, in place of its address.
        leaderName = m['name'] as String? ?? leaderName;
      case EnsembleMsg.state:
        final st = stateFromJson(m);
        state = st;
        onLeaderMoved?.call(st);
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
    labels: s.labels,
  );

  void _leaderGone() {
    _leader = null;
    _stopFrames();
    if (role == EnsembleRole.follow) {
      role = EnsembleRole.none;
      code = null;
      leaderName = null;
      mirror = null;
      _notify();
    }
  }

  /// This library's copy of the score the leader is on, if any.
  Score? get leaderScore => switch (state) {
    final st? => Ensemble._scoreFor(st.uid, st.title),
    null => null,
  };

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

  /// Spread: this device's page was turned (or swiped) by [dir].
  void turnSpread(int dir) =>
      _leader?.send({'t': EnsembleMsg.turn, 'dir': dir});

  /// Spread: a tap on the mirrored page at [at] (page fractions), for a
  /// link or button there.
  void tapSpread(int page, Offset at) => _leader?.send({
    't': EnsembleMsg.tap,
    'page': page,
    'x': at.dx,
    'y': at.dy,
  });

  void _startFrames() {
    _frames?.cancel();
    _frames = Timer.periodic(
      const Duration(milliseconds: 800),
      (_) => unawaited(_sendFrame()),
    );
  }

  void _stopFrames() {
    _frames?.cancel();
    _frames = null;
  }

  Future<void> _sendFrame() async {
    if (_capturing) return;
    final boundary = Ensemble.screenKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    _capturing = true;
    try {
      final view = ui.PlatformDispatcher.instance.views.firstOrNull;
      final ratio = view == null ? 1.0 : 1 / view.devicePixelRatio;
      final img = await boundary.toImage(pixelRatio: ratio * 0.75);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) return;
      _leader?.send({
        't': EnsembleMsg.frame,
        'png': base64Encode(Uint8List.sublistView(data)),
      });
    } on Object {
      return;
    } finally {
      _capturing = false;
    }
  }
}
