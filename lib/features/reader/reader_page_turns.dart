part of 'reader_screen.dart';

/// Page position and turning for [ReaderScreen]: the first/last page
/// toast, the piece pill and, in a setlist, turning past the end straight
/// into the neighbouring piece.
mixin _PageTurns on State<ReaderScreen>, _InFront, _SetlistPages {
  /// The open score as the library has it now (its details may have been
  /// edited since it opened).
  Score get _score => Library.shared.tryById(_current.id) ?? _current;

  @override
  int _page = 0;

  /// Half page view, half-way through a turn: the next page's top shows
  /// over this page's bottom.
  bool _half = false;

  /// Direction of the last turn (for the page animation).
  int _direction = 0;

  /// The last page change was a jump, not a turn: scrolling pages go straight
  /// there ([ScoreView.jumped]). Every [_goTo] jumps, except to the next or
  /// previous page when following a leader or practice audio.
  bool _jumped = false;
  String? _toast;
  Timer? _toastTimer;

  /// The toast is a score/setlist edge message: drawn large, mid-screen.
  bool _edgeToast = false;

  /// The piece pill in the corner, shown for a moment after turning into
  /// this piece from the previous one in a setlist.
  bool _piecePill = false;
  Timer? _pieceTimer;

  ReaderPrefs get _prefs;

  /// Half page view: turns change half a page at a time.
  bool get _halfView;

  /// Turn by Page splits: turns stop at each page's own split line (and
  /// skip the pages marked to turn whole). Otherwise halves are 50/50.
  bool get _atSplits;

  /// After every page turn (teaches the audio its page turns). Not [moved]:
  /// the same page still shows, as half-way through a turn.
  void _pageTurned({bool moved = true});

  /// Audio is playing with "Stay on this score": turns past the score's
  /// ends are held back.
  @override
  bool get _audioHoldsScore;

  /// The controls (top bar, seek bar) show over the page.
  bool get _controls;

  /// The score's marks: which pages stop at their split.
  ScoreMarks get _marks;

  /// Performance mode goes on in the score a turn opens.
  ReaderSession get _session;

  /// Ticks when a turn changed the page and only the page view needs
  /// building again ([_showTurn]).
  final _turnTick = ValueNotifier<int>(0);

  /// Ticks when only the controls over the page changed (shown, hidden,
  /// the autoscroll transport closed): they build again, the page and
  /// everything else don't ([_setChrome]).
  @override
  final _chromeTick = ValueNotifier<int>(0);

  /// Changes what the controls show without building the page again.
  void _setChrome(VoidCallback change) {
    change();
    _chromeTick.value++;
  }

  /// Something on screen besides the page view shows the page (the
  /// controls, a popover or card, markup...): a turn rebuilds it all.
  bool get _turnShowsElsewhere;

  /// [_page] (and [_half], [_direction]) changed by a turn: rebuild the
  /// whole reader when [full] (see [_turnShowsElsewhere], taken before
  /// the change), else only the page view.
  void _showTurn(bool full);

  void _disposeTurns() {
    _turnTick.dispose();
    _chromeTick.dispose();
    _toastTimer?.cancel();
    _pieceTimer?.cancel();
  }

  /// After a turn into this piece: name it for a moment, so the performer
  /// knows they've landed in the right piece. Nothing else appears over
  /// the music.
  void _announceArrival({bool alreadyShown = false}) {
    const shown = Duration(milliseconds: 1800);
    _pieceTimer?.cancel();
    if (!alreadyShown) _setChrome(() => _piecePill = true);
    // Screen readers hear it too: the page label alone only says the
    // count started again.
    if (_setlist case final l?
        when SemanticsBinding.instance.semanticsEnabled) {
      final where = context.l10n.readerSetlistPosition(
        _pieceSlot + 1,
        l.scoreIds.length,
      );
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          '${_score.title}, $where',
          Directionality.of(context),
        ),
      );
    }
    _pieceTimer = Timer(shown, () => _setChrome(() => _piecePill = false));
  }

  void _showToast(
    String message, {
    bool edge = false,
    Duration shown = const Duration(milliseconds: 1600),
  }) {
    _toastTimer?.cancel();
    setState(() {
      _toast = message;
      _edgeToast = edge;
    });
    _toastTimer = Timer(shown, () => setState(() => _toast = null));
  }

  /// Two pages turned one side at a time (Page advance › Alternate sides).
  bool get _alternate => _twoUp && _opts.advance == PageAdvance.alternate;

  /// The first page of the last spread of a score [count] pages long.
  int _lastSpread(int count, {bool? twoUp}) {
    final last = count - 1;
    if (!(twoUp ?? _twoUp)) {
      // Ensemble spread: another device shows the facing page.
      final spread =
          Ensemble.shared.leadsSpread && !_opts.continuous && !_opts.reflow;
      return spread ? last - last % 2 : last;
    }
    return switch (_opts.advance) {
      PageAdvance.alternate || PageAdvance.single => math.max(0, count - 2),
      _ => last - last % 2,
    };
  }

  /// This piece's last spread, its spreads paired as they are now: after
  /// a turn on from the piece before, they can start on its second page
  /// ([_destination]).
  int _endSpread(int count) {
    if (!_spreadTurns) return _lastSpread(count);
    final last = count - 1;
    return math.max(0, last - (last - _page % 2) % 2);
  }

  /// [page] moved to the start of its spread, keeping the spreads paired
  /// as they are now (see [_endSpread]). A one-page advance may start
  /// on either parity, including the final pair of an odd-length piece.
  int _alignSpread(int page) {
    if (_spreadTurns) return math.max(0, page - (page - _page % 2) % 2);
    return _twoUp ? math.min(page, _turnLimit(_pageCount)) : page;
  }

  /// Turns go a whole spread at a time: two-up by Page advance's default,
  /// or with another device showing the facing page (Ensemble spread), in
  /// pages, not scrolling.
  bool get _spreadTurns =>
      (_twoUp &&
          _opts.advance != PageAdvance.single &&
          _opts.advance != PageAdvance.alternate) ||
      (Ensemble.shared.leadsSpread && !_opts.continuous && !_opts.reflow);

  PiecePage? _destination(int dir) {
    final pieces = _pieces;
    if (pieces == null ||
        _pieceIndex < 0 ||
        _audioHoldsScore ||
        GeneralSettings.shared.flip == FlipScores.off) {
      return null;
    }
    final page = _page;
    if (dir > 0 &&
        _twoUp &&
        !_spreadTurns &&
        _page == _pageCount - 1 &&
        _bridgesOn(_pieceIndex)) {
      final next = _adjacent(_pieceIndex, 1);
      if (pieces.pagesIn(next) == 1 &&
          _adjacent(next, 1) >= pieces.scores.length) {
        return null;
      }
    }
    PiecePage? by(int delta) => movePages(
      from: (piece: _pieceIndex, page: page),
      delta: delta,
      length: pieces.scores.length,
      count: (i) => pieces.failed(i)
          ? 0
          : pieces.pagesIn(i) == 0
          ? null
          : pieces.pagesIn(i),
    );
    if (!_spreadTurns) return by(dir);
    // Only one page before this piece's first: a spread back would pass it.
    return by(dir * 2) ?? (dir < 0 && page == 0 ? by(-1) : null);
  }

  void _sequenceEdge(bool end) {
    final pieces = _pieces;
    if (pieces == null || _pieceIndex < 0 || _audioHoldsScore) {
      return _goTo(end ? _endSpread(_pageCount) : 0);
    }
    final index = _adjacent(end ? pieces.scores.length : -1, end ? -1 : 1);
    if (index < 0 || index >= pieces.scores.length) return;
    // With Flip between scores off, no spread runs into the next piece.
    if (end &&
        pieces.ready &&
        (_spreadTurns || _twoUp) &&
        GeneralSettings.shared.flip != FlipScores.off) {
      final last = pieces.pageCount - 1;
      final offset = pieces.startOf(_pieceIndex) + _page;
      final at = pieces.locate(
        math.max(0, last - (_spreadTurns ? (last - offset) % 2 : 1)),
      );
      return _openPiece(
        at.piece,
        page: at.page,
        turn: true,
        direction: 1,
        controls: _controls,
      );
    }
    if (index == _pieceIndex) return _goTo(end ? _endSpread(_pageCount) : 0);
    _openPiece(index, page: end ? -1 : 0, controls: _controls);
  }

  int get _pageCount;

  /// The open score's PDF is here but won't open, as last built.
  bool _wontOpen = false;

  /// On a setlist piece whose PDF is missing (or still on its way), or
  /// won't open: a notice shows in place of its pages.
  bool get _onMissingPiece =>
      _setlist != null &&
      _pieceSlot >= 0 &&
      (_wontOpen || Library.isMissing(_score));

  void _pieceStart(int dir) {
    if (_audioHoldsScore) return;
    if (_pieceIndex < 0) {
      final i = _onMissingPiece ? _pieceToward(dir) : null;
      if (i != null) _openPiece(i, direction: dir, controls: _controls);
      return;
    }
    final index = _adjacent(_pieceIndex, dir);
    if (index < 0 || index >= _pieces!.scores.length) return;
    _openPiece(index, direction: dir, controls: _controls);
  }

  // Manual and timed turns share the same local limit. When a second
  // page can come from the next entry, its first page is still to come.
  int _turnLimit(int count, {bool continuePlaying = true}) {
    if (!_twoUp || _spreadTurns) return count - 1;
    final bridge = continuePlaying && _bridgesOn(_pieceIndex);
    if (bridge) return count - 1;
    return math.max(0, count - 2);
  }

  PiecePage? _pendingTurn;
  final _waitingTurns = <int>[];
  void _resumeTurns();
  void _stopAtEdge();

  /// Turns once [target]'s piece is open. [facing]: its first page belongs
  /// beside this piece's last one, and showing it there is the whole turn.
  Future<void> _awaitTurn(
    PiecePage target,
    int dir,
    bool half, {
    bool facing = false,
  }) async {
    final revision = _pieceRevision;
    final page = _page;
    _awaited = null;
    setState(() => _pendingTurn = target);
    final pieces = _pieces!;
    await pieces.ensureAvailable(target.piece);
    if (!mounted || revision != _pieceRevision || _pendingTurn != target) {
      return;
    }
    setState(() => _pendingTurn = null);
    if (facing && _bridgesOn(_pieceIndex)) {
      // It shows beside this last page now: that was the turn.
      return _resumeTurns();
    }
    if (pieces.documentAt(target.piece) != null ||
        pieces.failed(target.piece)) {
      _turnPastEnd(dir, half: half);
    }
    if (_pendingTurn == null) {
      if (_pieceRevision == revision && _page == page) _stopAtEdge();
      _resumeTurns();
    }
  }

  void _turn(int dir, int count) {
    _awaited = null;
    if (_pendingTurn != null) {
      _waitingTurns.add(dir);
      return;
    }
    _pieces?.activity();
    if (_halfView) {
      // In a setlist the next piece's top shows over the last page's
      // bottom before the turn goes on into it.
      final follows = !_audioHoldsScore && _hasNeighbour(1);
      final t = halfTurn(
        _page,
        half: _half,
        dir: dir,
        count: count,
        stopsAt: _atSplits ? _marks.stopsAt : null,
        nextPiece: follows,
      );
      if (t == null) {
        // Back past the top: half-way into the previous piece's last page.
        return _turnPastEnd(dir, half: dir < 0 && !_half);
      }
      final full = _turnShowsElsewhere;
      final moved = t.page != _page;
      _page = t.page;
      // Half-way only through a page that fits the screen.
      _half = t.half && _halfView;
      _direction = dir;
      _showTurn(full);
      return _pageTurned(moved: moved);
    }
    // Page advance: two-up turns a whole spread unless set to single pages
    // or alternate sides. With another device showing the facing page
    // (Ensemble spread), two pages at a time, like a book.
    final step = _spreadTurns ? 2 : 1;
    var target = _page + dir * step;
    // Spreads that start on the second page: the first still comes before
    // the score (or setlist) has run out.
    if (target < 0 && _page > 0 && _destination(dir) == null) target = 0;
    if (target < 0 || target > _turnLimit(count)) return _turnPastEnd(dir);
    final full = _turnShowsElsewhere;
    _page = target;
    // Left half-way by a page that fits: not this one's.
    _half = false;
    _direction = dir;
    _showTurn(full);
    _pageTurned();
  }

  /// A turn past the first/last page: in a setlist it opens the previous /
  /// next piece; outside one (or at the setlist's ends) it shows a toast.
  /// A setlist piece opens on the page next to this one: the previous
  /// piece on its last page, half-way through it with [half] (half-page
  /// turns). [swiped]: the swipe already brought it in.
  void _turnPastEnd(int dir, {bool swiped = false, bool half = false}) {
    final l10n = context.l10n;
    // Reflow lays one page out over several screens: there the ends count.
    final edge = _pageCount == 1 && !_opts.reflow
        ? l10n.readerOnlyPage
        : dir > 0
        ? l10n.readerScoreEnd
        : l10n.readerScoreStart;
    // Audio playing with "Stay on this score": no moving on.
    if (_audioHoldsScore) {
      return _showToast(l10n.audioStayingOnScore, edge: true);
    }
    final flip = GeneralSettings.shared.flip;
    if (flip == FlipScores.off) return _showToast(edge, edge: true);
    final l = _setlist;
    if (l == null) {
      // Flip through the library, A–Z by title.
      if (flip != FlipScores.library) return _showToast(edge, edge: true);
      // Turning back, on its last page: the one before this.
      if (!_openInLibrary(
        dir,
        page: dir > 0 ? 0 : -1,
        perform: _session.performing,
      )) {
        _showToast(edge, edge: true);
      }
      return;
    }
    if (_pieceIndex < 0) return _showToast(edge, edge: true);
    // A piece whose PDF won't open is passed over, as a missing one is.
    final across =
        (_twoUp || _spreadTurns) && !_opts.continuous && !_opts.reflow;
    if (across && _spreadTurns && dir > 0 && _page == _pageCount - 1) {
      final next = _adjacent(_pieceIndex, 1);
      if (next < _pieces!.scores.length && _pieces!.documentAt(next) == null) {
        unawaited(_awaitTurn((piece: next, page: 0), dir, half, facing: true));
        return;
      }
    }
    final target = across ? _destination(dir) : null;
    final i = across ? target?.piece ?? -1 : _adjacent(_pieceIndex, dir);
    if (i < 0 || i >= _pieces!.scores.length) {
      // The setlist itself has run out, not only this score.
      return _showToast(
        dir > 0 ? l10n.readerSetlistEnd : l10n.readerSetlistStart,
        edge: true,
      );
    }
    final landing = target ?? (piece: i, page: dir > 0 ? 0 : -1);
    if (_pieces!.documentAt(i) == null) {
      unawaited(_awaitTurn(landing, dir, half));
      return;
    }
    // At the very end of single/alternate advance the final page
    // may already be visible as the right or left partner.
    if (_twoUp &&
        !_spreadTurns &&
        !_opts.continuous &&
        !_opts.reflow &&
        dir > 0 &&
        (_page < _pageCount - 1 ||
            (_pieces!.pagesIn(i) == 1 &&
                _adjacent(i, 1) >= _pieces!.scores.length))) {
      if (_page < _pageCount - 1 && _bridgesOn(_pieceIndex)) {
        return _turn(dir, _pageCount);
      }
      // The last page shows beside the next piece's first, once that's open.
      final next = _adjacent(_pieceIndex, 1);
      if (_page < _pageCount - 1 &&
          next < _pieces!.scores.length &&
          _pieces!.documentAt(next) == null) {
        unawaited(_awaitTurn((piece: next, page: 0), dir, half));
        return;
      }
      return _showToast(l10n.readerSetlistEnd, edge: true);
    }
    _openPiece(
      i,
      page: landing.page,
      direction: dir,
      swiped: swiped,
      // The controls stay as they were, as through a score's own pages.
      controls: _controls,
      turn: true,
      half: half,
    );
  }

  /// The setlist piece [dir] steps to; null, with a toast, at its ends.
  int? _pieceToward(int dir) {
    var from = _pieceIndex;
    if (from < 0) {
      // On a piece whose PDF is missing: from between the ones beside it.
      final before = _pieces!.entries.where((e) => e.slot < _pieceSlot).length;
      from = dir > 0 ? before - 1 : before;
    }
    // A piece whose PDF won't open is passed over, as a missing one is.
    final i = _adjacent(from, dir);
    if (i >= 0 && i < _pieces!.scores.length) return i;
    // The setlist itself has run out, not only this score.
    final l10n = context.l10n;
    _showToast(
      dir > 0 ? l10n.readerSetlistEnd : l10n.readerSetlistStart,
      edge: true,
    );
    return null;
  }

  /// Opens the score before or after this one in the library, A–Z by
  /// title, on [page] if given. False when there's none. Nothing opens
  /// with another screen in front (a MIDI pedal pressed there).
  bool _openInLibrary(int dir, {int? page, bool perform = false}) {
    if (!_mayLeave) return true;
    final all = [...Library.shared.visibleScores];
    // The order the library lists them in.
    sortScores(all, ScoreSort.title);
    final here = all.indexWhere((s) => s.id == _current.id);
    final i = here + dir;
    if (here < 0 || i < 0 || i >= all.length) return false;
    replaceReader(
      context,
      all[i],
      continuing: true,
      direction: dir,
      page: page,
      perform: perform,
    );
    return true;
  }
}
