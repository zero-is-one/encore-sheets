part of 'reader_screen.dart';

/// The reader in an Ensemble session: leading (telling the followers
/// where it is, drawing the other half of the spread, turning when a
/// spread follower turns or taps a link there) and following (going where
/// the leader goes, the remote control's commands, and telling the leader
/// where this device is and how it's held).
extension _EnsembleReader on _ReaderScreenState {
  void _joinEnsemble() {
    final e = Ensemble.shared
      ..onLeaderMoved = _leaderMoved
      ..onCommand = _remoteCommand
      ..onFollowerTurn = _followerTurned
      ..onFollowerTap = _followerTapped
      ..onCopyWanted = _copyWanted
      ..drawPage = _drawForSpread;
    // Following into this score: start where the leader is.
    final st = e.state;
    if (e.role == EnsembleRole.follow &&
        st != null &&
        sameScore(st.uid, st.title, _current.uid, _current.title)) {
      _page = st.page;
    }
    _ink.addListener(_inkChanged);
  }

  void _leaveEnsemble() {
    final e = Ensemble.shared;
    if (e.onLeaderMoved == _leaderMoved) {
      e
        ..onLeaderMoved = null
        ..onCommand = null
        ..onFollowerTurn = null
        ..onFollowerTap = null
        ..onCopyWanted = null
        ..drawPage = null;
    }
    _ink.removeListener(_inkChanged);
  }

  /// The ink changed: spread followers get the pages drawn again.
  void _inkChanged() {
    if (Ensemble.shared.role == EnsembleRole.lead) {
      Ensemble.shared.redrawMirrors();
    }
  }

  /// Following a session: the leader turned a page or changed score.
  void _leaderMoved(EnsembleState st) {
    final e = Ensemble.shared;
    if (!mounted) return;
    if (!sameScore(st.uid, st.title, _score.uid, _score.title)) {
      if (!e.followsScores) return;
      final match = e.leaderScore;
      if (match == null) {
        return _showToast(context.l10n.readerLeaderOn(st.title));
      }
      // A piece of the setlist this reader is playing: on to it in place,
      // the setlist going on, as a turn into it would.
      final index = _pieces?.indexOf(match) ?? -1;
      if (index >= 0) {
        return _openPiece(
          index,
          page: e.followsPages ? st.page : 0,
          direction: index > _pieceIndex ? 1 : -1,
          controls: _controls,
          turn: true,
        );
      }
      return replaceReader(context, match, continuing: true);
    }
    if (!e.followsPages) return;
    final target = st.page.clamp(0, _pageCount - 1);
    if (target != _page) _goTo(target, glide: true);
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
        if (page != null) _goTo(page.clamp(0, _pageCount - 1), glide: true);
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
    if (index != _pieceIndex) return _intoPiece(index, run);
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
    Ensemble.shared.role,
    Presenter.shared.screens.length,
    // The next setlist piece opened, to share the last page's spread.
    _bridgesOn(_pieceIndex),
  );

  void _sendPage() {
    WindowMode.onPage?.call(_score, _page);
    final e = Ensemble.shared;
    if (e.role == EnsembleRole.lead) {
      e.publish((title: _score.title, uid: _score.uid, page: _page));
    } else if (e.role == EnsembleRole.follow) {
      e.report(
        PeerStatus(
          name: '',
          portrait: _portrait,
          title: _score.title,
          uid: _score.uid,
          page: _page,
          pages: _pageCount,
          halfTurns: _halfView,
        ),
      );
    }
    if (Presenter.shared.screens.isNotEmpty && !Library.isMissing(_score)) {
      final path = Library.pathOf(_score);
      Presenter.shared.show(
        PresentPage(
          // The second screen opens the whole PDF: an item's pages start
          // part-way through its parent's.
          page: _page + (_score.isItem ? _score.from : 0),
          path: path,
          asset: path == null ? Library.assetOf(_score) : null,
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
    final path = Library.pathOf(next);
    return PresentPage(
      page: next.isItem ? next.from : 0,
      path: path,
      asset: path == null ? Library.assetOf(next) : null,
    );
  }
}
