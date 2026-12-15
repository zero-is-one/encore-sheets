part of 'reader_screen.dart';

/// Page position and turning for [ReaderScreen]: the first/last page
/// toast, the piece pill and, in a setlist, turning past the end straight
/// into the neighbouring piece.
mixin _PageTurns on State<ReaderScreen>, _SetlistPages {
  /// The open score as the library has it now (its details may have been
  /// edited since it opened).
  Score get _score => Library.shared.tryById(_current.id) ?? _current;

  int _page = 0;

  /// Half page view, half-way through a turn: the next page's top shows
  /// over this page's bottom.
  bool _half = false;

  /// Direction of the last turn (for the page animation).
  int _direction = 0;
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

  /// After every page turn (teaches the audio its page turns).
  void _pageTurned();

  /// Audio is playing with "Stay on this score": turns past the score's
  /// ends are held back.
  bool get _audioHoldsScore;

  /// The controls (top bar, seek bar) show over the page.
  bool get _controls;

  /// The score's marks: which pages stop at their split.
  ScoreMarks get _marks;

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
  void _announceArrival() {
    const shown = Duration(milliseconds: 1800);
    _pieceTimer?.cancel();
    setState(() => _piecePill = true);
    // Screen readers hear it too: the page label alone only says the
    // count started again.
    if (widget.setlist case final l?) {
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
    _pieceTimer = Timer(shown, () => setState(() => _piecePill = false));
  }

  void _showToast(String message, {bool edge = false}) {
    _toastTimer?.cancel();
    setState(() {
      _toast = message;
      _edgeToast = edge;
    });
    _toastTimer = Timer(
      const Duration(milliseconds: 1600),
      () => setState(() => _toast = null),
    );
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
      PageAdvance.alternate => math.max(0, count - 2),
      PageAdvance.single => last,
      _ => last - last % 2,
    };
  }

  /// This piece's last spread, its spreads paired as they are now: after
  /// a turn on from the piece before, they can start on its second page
  /// ([_pageAcross]).
  int _endSpread(int count) {
    if (!_spreadTurns) return _lastSpread(count);
    final last = count - 1;
    return math.max(0, last - (last - _page % 2) % 2);
  }

  /// [page] moved to the start of its spread, keeping the spreads paired
  /// as they are now (see [_endSpread]). Alternate sides keeps even pages
  /// on the left.
  int _alignSpread(int page) {
    if (_spreadTurns) return math.max(0, page - (page - _page % 2) % 2);
    return _twoUp ? page - page % 2 : page;
  }

  /// Turns go a whole spread at a time: two-up by Page advance's default,
  /// or with another device showing the facing page (Ensemble spread).
  bool get _spreadTurns =>
      (_twoUp &&
          _opts.advance != PageAdvance.single &&
          _opts.advance != PageAdvance.alternate) ||
      Ensemble.shared.leadsSpread;

  /// Spreads in a setlist run on through the pieces as through one
  /// score. A piece's last page, showing alone, shares its spread with
  /// the next piece's first ([_bridgesOn]), so the turn on from there
  /// opens the next piece at its second page; and turning back shows the
  /// pages just before, the bridge again from a second page. The page the
  /// piece [dir] steps to opens on: -1 for its last spread.
  int _pageAcross(int dir) {
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return dir > 0 ? 0 : -1;
    if (!_spreadTurns) return dir > 0 ? 0 : -1;
    if (dir > 0) {
      final count = pieces.documentAt(i)?.pages.length ?? 0;
      final next = pieces.documentAt(i + 1)?.pages.length ?? 0;
      // Not from the last spread (a Buttons "next piece"): its start.
      if (next == 0 || _page < count - 2 || !_bridgesOn(i)) return 0;
      // A spread on from here, as in one long score.
      return (_page + 2 - count).clamp(0, next - 1);
    }
    final before = pieces.documentAt(i - 1)?.pages.length ?? 0;
    if (before == 0 || _page > 1 || !_bridgesOn(i - 1)) return -1;
    return (before + _page - 2).clamp(0, before - 1);
  }

  void _turn(int dir, int count) {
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
      _page = t.page;
      _half = t.half;
      _direction = dir;
      _showTurn(full);
      return _pageTurned();
    }
    // Page advance: two-up turns a whole spread unless set to single pages
    // or alternate sides. With another device showing the facing page
    // (Ensemble spread), two pages at a time, like a book.
    final step = _spreadTurns ? 2 : 1;
    final target = _page + dir * step;
    // Alternate sides in a setlist: past the last spread, the last page
    // and the next piece's first share one ([_bridgesOn]) before the turn
    // goes on into it, so still only one side changes at a time.
    final bridge =
        _alternate && step == 1 && !_audioHoldsScore && _bridgesOn(_pieceIndex);
    final last = _alternate && !bridge ? _lastSpread(count) : count - 1;
    if (target < 0 || target > last) return _turnPastEnd(dir);
    final full = _turnShowsElsewhere;
    _page = target;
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
    final edge = dir > 0 ? l10n.readerScoreEnd : l10n.readerScoreStart;
    // Audio playing with "Stay on this score": no moving on.
    if (_audioHoldsScore) {
      return _showToast(l10n.audioStayingOnScore, edge: true);
    }
    final flip = GeneralSettings.shared.flip;
    if (flip == FlipScores.off) return _showToast(edge, edge: true);
    final l = widget.setlist;
    if (l == null) {
      // Flip through the library, A–Z by title.
      if (flip != FlipScores.library) return _showToast(edge, edge: true);
      if (!_openInLibrary(dir)) _showToast(edge, edge: true);
      return;
    }
    if (_pieceIndex < 0) return _showToast(edge, edge: true);
    final i = _pieceToward(dir);
    if (i == null) return;
    _openPiece(
      i,
      page: half
          ? -1
          : i == _pieceIndex + dir
          ? _pageAcross(dir)
          : (dir > 0 ? 0 : -1),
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
    // A piece whose PDF won't open is passed over, as a missing one is.
    var i = _pieceIndex + dir;
    while (_pieces!.failed(i)) {
      i += dir;
    }
    if (i >= 0 && i < _pieces.scores.length) return i;
    // The setlist itself has run out, not only this score.
    final l10n = context.l10n;
    _showToast(
      dir > 0 ? l10n.readerSetlistEnd : l10n.readerSetlistStart,
      edge: true,
    );
    return null;
  }

  /// Opens the score before or after this one in the library, A–Z by
  /// title, on [page] if given. False when there's none.
  bool _openInLibrary(int dir, {int? page, bool perform = false}) {
    final all = [...Library.shared.visibleScores]
      ..sort((a, b) => a.title.compareTo(b.title));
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
