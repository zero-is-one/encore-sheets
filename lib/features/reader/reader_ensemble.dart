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
      presenterChanged = r._presenterChanged,
      setlistPutBack = r._setlistPutBack;

  final ValueChanged<EnsembleState> leaderMoved;
  final VoidCallback ensembleChanged;
  final VoidCallback sharedChanged;
  final VoidCallback tabsChanged;
  final VoidCallback coverChanged;
  final VoidCallback presenterChanged;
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
    _ledSpread = e.leadsSpread;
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
    if (!mounted) return;
    if (Ensemble.shared.leadsSpread != _ledSpread) _spreadChanged();
    if (_publishKey == _published) return;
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

  void _copyWanted(String device, String title) {
    if (mounted) _showToast(context.l10n.ensembleCopyWanted(device, title));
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
