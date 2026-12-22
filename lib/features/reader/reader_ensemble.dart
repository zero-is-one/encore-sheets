part of 'reader_screen.dart';

/// What a reader hands to things that outlive it, each made once: an
/// extension's method is a new one each time it's named, which
/// removeListener (or ==) wouldn't find.
class _Links {
  _Links(_ReaderScreenState r)
    : leaderMoved = r._leaderMoved,
      ensembleChanged = r._ensembleChanged,
      sharedChanged = r._sharedChanged,
      tabsChanged = r._tabsChanged,
      coverChanged = r._coverChanged,
      setlistPutBack = r._setlistPutBack;

  final ValueChanged<EnsembleState> leaderMoved;
  final VoidCallback ensembleChanged;
  final VoidCallback sharedChanged;
  final VoidCallback tabsChanged;
  final VoidCallback coverChanged;
  final VoidCallback setlistPutBack;
}

/// The reader in an Ensemble session: leading (telling the followers
/// where it is, drawing the other half of the spread, turning when a
/// spread follower turns or taps a link there) and following (going where
/// the leader goes, the remote control's commands, and telling the leader
/// where this device is and how it's held).
extension _EnsembleReader on _ReaderScreenState {
  void _joinEnsemble() {
    final e = Ensemble.shared
      ..onLeaderMoved = _links.leaderMoved
      ..onCommand = _remoteCommand
      ..onFollowerTurn = _followerTurned
      ..onFollowerTap = _followerTapped
      ..onCopyWanted = _copyWanted
      ..onEnded = _leaderEnded
      ..drawPage = _drawForSpread
      ..addListener(_links.ensembleChanged);
    // Following into this score: start where the leader is.
    if (e.followsPages &&
        !(e.leaderRemote && e.beenOnLeaders) &&
        _followsHere) {
      _page = e.state!.page;
    }
    _ink.addListener(_inkListener);
    // One shared for a session isn't taken away while it's read.
    SharedScores.shared
      ..reading(widget.score.id, shown: true)
      ..addListener(_links.sharedChanged);
  }

  /// This reader shows the score the leader is on, and its pages turn with
  /// the leader's.
  bool get _followsHere {
    final e = Ensemble.shared;
    return e.role == EnsembleRole.follow &&
        e.isLeaderScore(_score) &&
        e.matchOf(_score) == PageMatch.follows;
  }

  void _leaveEnsemble() {
    final e = Ensemble.shared;
    // Not those of a reader that has replaced this one.
    if (e.onLeaderMoved == _links.leaderMoved) {
      e
        ..onLeaderMoved = null
        ..onCommand = null
        ..onFollowerTurn = null
        ..onFollowerTap = null
        ..onCopyWanted = null
        ..onEnded = null
        ..drawPage = null;
    }
    e.removeListener(_links.ensembleChanged);
    _ink.removeListener(_inkListener);
    final shared = SharedScores.shared..removeListener(_links.sharedChanged);
    final id = widget.score.id;
    // Not while the widgets are being taken down: others listen too.
    scheduleMicrotask(() => shared.reading(id, shown: false));
  }

  /// Something about the session changed: what's sent may have too, also
  /// while the Ensemble card is open and nothing else here builds.
  void _ensembleChanged() {
    if (!mounted || _publishKey == _published) return;
    _publishPage();
    WidgetsBinding.instance.scheduleFrame();
  }

  /// The shared score open here was kept: on with the library's.
  void _sharedChanged() {
    final to = SharedScores.shared.keptAs(_current.id);
    final score = to == null ? null : Library.shared.tryById(to);
    if (!mounted || score == null || _onToKept) return;
    if (!_inFront) return _whenBackInFront(#kept, _sharedChanged);
    _onToKept = true;
    replaceReader(
      context,
      score,
      page: _page,
      instant: true,
      controls: _controls,
    );
  }

  void _leaderEnded(String leader) {
    if (mounted) _showToast(context.l10n.ensembleLeaderEnded(leader));
  }

  /// The leader is gone for the moment. Under everything else, and it
  /// takes no taps.
  Widget _connectionNotice(EdgeInsets safe) => Positioned(
    top:
        safe.top +
        (_session.performing
            ? 10
            : _controls
            ? 62 + _tabsHeight
            : 12),
    left: 12,
    right: 12,
    child: Align(
      alignment: AlignmentDirectional.topEnd,
      child: ConnectionNotice(quiet: _session.performing),
    ),
  );

  /// What the player must know or decide about the leader's scores.
  Widget _sharedNotices(EdgeInsets safe, {required bool aboveSeek}) =>
      Positioned(
        left: 12,
        right: 12,
        bottom: 16 + safe.bottom + (aboveSeek ? 60 : 0),
        child: Center(
          heightFactor: 1,
          child: SharedNotices(score: _score, onToast: _showToast),
        ),
      );

  /// Whether [s] may not be shared on, changed as a file or put in the
  /// library's lists, because a leader shared it for a session. Says so.
  bool _sharedOnly(Score s) {
    if (!SharedScores.has(s)) return false;
    final leader = SharedScores.shared.leaderOf(s.id) ?? '';
    _showToast(context.l10n.ensembleSharedOnly(leader));
    return true;
  }

  /// The ink changed: spread followers get the pages drawn again.
  void _inkChanged() {
    if (Ensemble.shared.role == EnsembleRole.lead) {
      Ensemble.shared.redrawMirrors();
    }
  }

  /// Back in front after another screen: to where the leader is now.
  void _catchUp() {
    final e = Ensemble.shared;
    if (e.role != EnsembleRole.follow) return;
    if (e.state case final st?) _leaderMoved(st);
  }

  /// Following a session: the leader turned a page or changed score. What
  /// takes another screen waits while one is in front ([_InFront]).
  void _leaderMoved(EnsembleState st) {
    final e = Ensemble.shared;
    if (!mounted) return;
    // Back with the leader: this tablet is the other page again.
    if (e.spreadPaused && e.spread && !e.away) {
      if (!_inFront) return _whenBackInFront(#leader, _catchUp);
      e.spreadPaused = false;
      unawaited(MirrorScreen.open(context));
      return;
    }
    if (!e.isLeaderScore(_score)) {
      // Another version of the piece open here isn't another piece.
      if (!e.followsScores && !e.isLeaderPiece(_score)) return;
      final match = e.leaderScore;
      if (match == null) return _sayLeaderOn(st, coming: e.coming);
      if (match.id == _score.id) return;
      // Its own pages (another version), or not compared yet: where it was
      // left. Once they prove the same, on to the leader's page.
      final page = e.followsPages && e.matchOf(match) == PageMatch.follows
          ? st.page
          : ReaderMemory.lastPage[match.id] ?? 0;
      // A piece of the setlist this reader is playing: on to it in place,
      // the setlist going on, as a turn into it would.
      final index = _pieces?.indexOf(match) ?? -1;
      if (index >= 0) {
        return _openPiece(
          index,
          page: page,
          direction: index > _pieceIndex ? 1 : -1,
          controls: _controls,
          turn: true,
        );
      }
      if (!_inFront) return _whenBackInFront(#leader, _catchUp);
      return replaceReader(
        context,
        match,
        continuing: true,
        page: page,
        perform: _session.performing,
      );
    }
    if (!e.followsPages || !_followsHere) return;
    _followTo(st.page);
  }

  /// To 0-based [page], as told by the leader. While this device's PDF is
  /// still opening its pages aren't counted yet: it opens there.
  void _followTo(int page) {
    if (_view.currentState == null) return _update(() => _page = page);
    final target = page.clamp(0, _pageCount - 1);
    if (target != _page) _goTo(target, glide: true);
  }

  /// The leader is on a score that isn't here (yet): says so, once for each.
  void _sayLeaderOn(EnsembleState st, {required bool coming}) {
    final now = (st.uid, st.title, coming);
    if (now == _toldLeaderOn) return;
    _toldLeaderOn = now;
    final l10n = context.l10n;
    _showToast(
      coming
          ? l10n.ensembleGettingScore(st.title)
          : l10n.readerLeaderOn(st.title),
    );
  }

  /// Following: a remote control button.
  void _remoteCommand(RemoteCommand c, int? page) {
    if (!mounted) return;
    switch (c) {
      case RemoteCommand.next:
        _onAction(ReaderAction.next);
      case RemoteCommand.previous:
        _onAction(ReaderAction.previous);
      case RemoteCommand.page:
        if (page != null) _followTo(page);
      case RemoteCommand.up || RemoteCommand.down:
        final dir = c == RemoteCommand.down ? 1 : -1;
        // Upright with half-page turns on: half a page; else the page's
        // top or bottom.
        if (_halfView && _portrait) return _view.currentState?.step(dir);
        _view.currentState?.showPoint(_page, dir > 0 ? 1 : 0);
    }
  }

  bool get _portrait {
    final size = MediaQuery.sizeOf(context);
    return size.height > size.width;
  }

  /// Leading: a spread follower turned its page.
  void _followerTurned(int dir) {
    if (mounted) _onAction(dir > 0 ? ReaderAction.next : ReaderAction.previous);
  }

  /// Leading: a spread follower tapped [at] on page [page], where it shows
  /// a link or button.
  void _followerTapped(int page, Offset at) {
    if (!mounted) return;
    final shown = _spreadPageAt(page);
    if (shown == null) return;
    final (:index, :document, page: p, :marks, ink: _) = shown;
    final aspect = _aspectOf(document, marks, p, cropped: false);
    final links = [
      for (final l in marks.links)
        if (l.from == p) l,
    ];
    final buttons = [
      for (final b in marks.buttons)
        if (b.page == p) b,
    ];
    final hit = hitMark(
      [for (final l in links) l.at, for (final b in buttons) b.at],
      at,
      aspect,
    );
    if (hit == null) return;
    void run() => hit < links.length
        ? _jump(links[hit])
        : _runButton(buttons[hit - links.length]);
    // On the neighbouring piece's page: on into it, then run it there.
    if (index != _pieceIndex) return _intoPiece(index, p, run);
    run();
  }

  /// Page [page] of this score as a spread follower shows it; past its
  /// ends, in a setlist, the neighbouring piece's page there, as in one
  /// long score ([_bridgesOn]). Null past those.
  ({int index, PdfDocument document, int page, ScoreMarks marks, ScoreInk ink})?
  _spreadPageAt(int page) {
    final doc = _shownDocument;
    if (doc == null) return null;
    final count = doc.pages.length;
    if (page >= 0 && page < count) {
      return (
        index: _pieceIndex,
        document: doc,
        page: page,
        marks: _marks,
        ink: _ink,
      );
    }
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return null;
    final index = _adjacent(i, page < 0 ? -1 : 1);
    if (!_bridgesOn(page < 0 ? index : i)) return null;
    final other = pieces.documentAt(index);
    if (other == null) return null;
    final at = page < 0 ? other.pages.length + page : page - count;
    if (at < 0 || at >= other.pages.length) return null;
    final id = pieces.scores[index].id;
    return (
      index: index,
      document: other,
      page: at,
      marks: ScoreMarks.of(id),
      ink: ScoreInk.of(id),
    );
  }

  void _copyWanted(String device, String title) {
    if (mounted) _showToast(context.l10n.ensembleCopyWanted(device, title));
  }

  /// Leading: page [page] for a spread follower, with its ink, links and
  /// buttons; past the score's ends in a setlist, the neighbouring
  /// piece's ([_spreadPageAt]). Null past those.
  Future<MirrorFrame?> _drawForSpread(int page) async {
    final shown = _spreadPageAt(page);
    if (shown == null) return null;
    final (index: _, :document, page: at, :marks, :ink) = shown;
    final p = document.pages[at];
    final png = await pageWithInk(p, ink, at, dpi: 110);
    return MirrorFrame(
      page: page,
      png: png,
      aspect: p.width / p.height,
      marks: [
        for (final l in marks.links)
          if (l.from == at)
            MirrorMark(at: l.at, label: l.label, color: l.color, button: false),
        for (final b in marks.buttons)
          if (b.page == at)
            MirrorMark(at: b.at, label: b.label, color: b.color, button: true),
      ],
    );
  }

  /// Leading a session: tells the followers where this reader is; following
  /// one, tells the leader. With a second screen connected, it follows too
  /// (Tools › Present). Runs on every build, so it sends only when
  /// something it sends (or who it sends to) changed, and only after the
  /// frame: a turn's frame just shows the page.
  void _publishPage() {
    if (_publishQueued || _publishKey == _published) return;
    _publishQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _publishQueued = false;
      if (!mounted) return;
      _published = _publishKey;
      _sendPage();
    });
  }

  Object get _publishKey => (
    _score.id,
    // A rename retitles a score window.
    _score.title,
    _page,
    _twoUp,
    _opts.paper,
    _portrait,
    _halfView,
    // A page edit makes another PDF of it.
    documentVersion(_score),
    Ensemble.shared.role,
    Ensemble.shared.sessionId,
    _differs,
    Presenter.shared.screens.length,
    _drawnKey,
    // The next setlist piece opened, to share the last page's spread.
    _bridgesOn(_pieceIndex),
  );

  /// What a spread follower's page is drawn from, but for the ink: the
  /// document, and its marks. (Reflow's search for systems counts once,
  /// when it's done.)
  Object get _drawnKey => (
    _score.id,
    identityHashCode(_shownDocument),
    _marks.findingZones ? null : _marks.revision,
  );

  /// Following with another version than the leader's.
  bool get _differs {
    final e = Ensemble.shared;
    return e.role == EnsembleRole.follow &&
        e.isLeaderScore(_score) &&
        e.matchOf(_score) == PageMatch.different;
  }

  void _sendPage() {
    WindowMode.onPage?.call(
      _score,
      _page,
      setlist: widget.setlist,
      slot: _pieceSlot,
    );
    final e = Ensemble.shared;
    if (e.role == EnsembleRole.lead) {
      e.share(_score, widget.setlist?.scores ?? const []);
      final page = (title: _score.title, uid: _score.uid, page: _page);
      final drawn = _drawnKey;
      // A move draws the page anyway.
      final redraw = e.state == page && _drawn != null && _drawn != drawn;
      _drawn = drawn;
      e.publish(page);
      if (redraw && !_marks.findingZones) e.redrawMirrors();
    } else if (e.role == EnsembleRole.follow) {
      if (e.isLeaderScore(_score)) e.beenOnLeaders = true;
      e.report(
        PeerStatus(
          name: '',
          portrait: _portrait,
          title: _score.title,
          uid: _score.uid,
          page: _page,
          pages: _pageCount,
          halfTurns: _halfView,
          different: _differs,
        ),
      );
    }
    if (Presenter.shared.screens.isNotEmpty && !Library.isMissing(_score)) {
      Presenter.shared.show(
        PresentPage.of(
          _score,
          _page,
          twoUp: _twoUp,
          paper: _opts.paper,
          beside: _presentBeside(),
        ),
      );
    }
  }

  /// Two-up on this piece's last page in a setlist: the next piece's
  /// first page, which shares the spread ([_bridgesOn]), for the second
  /// screen.
  PresentPage? _presentBeside() {
    final count = _shownDocument?.pages.length ?? 0;
    if (!_twoUp || _page != count - 1 || !_bridgesOn(_pieceIndex)) {
      return null;
    }
    final next = _pieces!.scores[_adjacent(_pieceIndex, 1)];
    if (Library.isMissing(next)) return null;
    return PresentPage.of(next, 0);
  }
}
