part of 'reader_screen.dart';

/// Automatic page turns and scrolling for [ReaderScreen], started from the
/// transport the button beside the seek bar opens (or a bound key). It
/// follows the view and never changes it:
///
/// - Paged: turns a page every [DisplayOptions.pageSeconds]. A countdown
///   ([_turnCountdown]) fills toward the next turn; "+5 s" buys time for
///   this page only; turning by hand (touch, pedal, key) restarts the
///   timer.
/// - Scroll and Reflow: glides on a screen every
///   [DisplayOptions.scrollSeconds] (Reflow:
///   [DisplayOptions.reflowSeconds], a screen of it holding less music);
///   with "Each move" ([DisplayOptions.scrollMove]) it moves that share of
///   a screen, then pauses, at the same speed. A tap on the centre pauses
///   it ([_tapWhileScrolling]).
///
/// At the end of the score it stops, or in a setlist (with "Continue to
/// next setlist piece") goes on into the next piece as through a page:
/// in Scroll view the setlist is one long list, and scrolling runs on
/// into the next piece's first page without a stop.
/// Nothing shows over the music when the controls are hidden.
mixin _Autoscroll on State<ReaderScreen>, _PageTurns, _DisplayOptions {
  /// Continuous scrolling moves every frame by the time since the last
  /// frame ([_onGlide]); turns, steps and countdowns check a timer
  /// ([_scrollTick]), by the time measured since its last check
  /// ([_sinceTick]).
  Timer? _scrollTick;
  bool _gliding = false;
  int? _glideFrame;
  Duration? _glideAt;
  final _sinceTick = Stopwatch();

  /// The transport (by the seek bar) is open.
  bool _transport = false;

  /// Paged: how far through this page's time it is (0–1), and whole
  /// seconds left before the turn.
  final _turnCountdown = ValueNotifier<({double progress, int left})>((
    progress: 0,
    left: 0,
  ));

  /// Paged timing: the page being timed, seconds spent on it, and seconds
  /// added with "+5 s".
  int _timedPage = 0;
  double _pageElapsed = 0;
  double _pageExtra = 0;

  /// Stepped auto-scroll: the share of a screen the last move went, which
  /// sets the wait before the next. Null before the first move.
  double? _lastMove;

  GlobalKey<ScoreViewState> get _view;
  set _controls(bool on);

  /// Another whole screen covers this one.
  bool get _covered;

  static const _tick = Duration(milliseconds: 50);

  /// The most one step moves on: after a stall (the app in the background)
  /// the music carries on from where it was, not leaps ahead.
  static const _maxStep = 0.2;

  void _disposeAutoscroll() {
    _stopTicking();
    _turnCountdown.dispose();
  }

  /// Auto-advance turns pages (the view isn't a scrolling one).
  bool get _autoTurns => !_scrollMode;

  /// Scrolling runs on into the next piece, the setlist one long list:
  /// with "Continue to next setlist piece", unless audio holds
  /// this score.
  bool get _scrollsOn => _opts.scrollNext && !_audioHoldsScore;

  double get _pageBudget => _opts.pageSeconds + _pageExtra;

  /// Seconds a screen in the view showing.
  int get _screenSeconds =>
      _opts.reflow ? _opts.reflowSeconds : _opts.scrollSeconds;

  void _toggleScroll() => _session.scrolling ? _stopScroll() : _startScroll();

  void _startScroll() {
    setState(() {
      _session.scrolling = true;
      _display = false;
      _transport = true;
    });
    _lastMove = null;
    _restartPageTimer();
    _startTicking();
  }

  void _stopScroll() {
    _stopTicking();
    _restartPageTimer();
    setState(() => _session.scrolling = false);
  }

  /// A tap that shows or hides the controls while the music scrolls by
  /// itself: what shows over the music goes first, and the music keeps
  /// moving; with nothing over it the tap pauses, and brings the controls
  /// and the play card back. False when the tap isn't this one's.
  bool _tapWhileScrolling() {
    if (!_session.scrolling || _autoTurns) return false;
    final over = _controls || (_transport && _prefs.alwaysShowSeek);
    if (!over) _stopScroll();
    setState(() => _controls = _transport = !over);
    return true;
  }

  /// A jump: automatic scrolling holds while the page moves there, then
  /// carries on from the landing.
  void _pauseScrollBriefly() {
    if (!_session.scrolling) return;
    _stopTicking();
    _scrollTick = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || !_session.scrolling) return;
      _restartPageTimer();
      _startTicking();
    });
  }

  /// Scrolling on without a break: the view moves a little every frame.
  bool get _glides => !_autoTurns && _opts.scrollMove.fraction == null;

  void _startTicking() {
    _stopTicking();
    if (_glides) {
      _gliding = true;
      _glideAt = null;
      _nextGlide();
    } else {
      _sinceTick
        ..reset()
        ..start();
      _scrollTick = Timer.periodic(_tick, (_) => _onTimer());
    }
  }

  /// A jump called off the turn auto-advance had stopped for: it goes on
  /// from where the jump lands.
  void _keepTicking() {
    if (_session.scrolling && _scrollTick == null && !_gliding) _startTicking();
  }

  void _stopTicking() {
    _scrollTick?.cancel();
    _scrollTick = null;
    _gliding = false;
    if (_glideFrame case final id?) {
      WidgetsBinding.instance.cancelFrameCallbackWithId(id);
    }
    _glideFrame = null;
  }

  void _nextGlide() =>
      _glideFrame = WidgetsBinding.instance.scheduleFrameCallback(_onGlide);

  /// A frame while gliding: on by the time since the last one.
  void _onGlide(Duration now) {
    _glideFrame = null;
    final last = _glideAt;
    _glideAt = now;
    // The view changed to one that turns or steps.
    if (!_glides) return _startTicking();
    if (last != null) {
      _advance(((now - last).inMicroseconds / 1e6).clamp(0.0, _maxStep));
    }
    // Still gliding (not stopped at the end, nor started again).
    if (_gliding && _glideFrame == null) _nextGlide();
  }

  void _onTimer() {
    final dt = _sinceTick.elapsedMicroseconds / 1e6;
    _sinceTick.reset();
    // The app is hidden or minimized: nobody sees the pages.
    if (WidgetsBinding.instance.lifecycleState
        case AppLifecycleState.hidden ||
            AppLifecycleState.paused ||
            AppLifecycleState.detached) {
      return;
    }
    if (_glides) return _startTicking();
    _advance(dt.clamp(0.0, _maxStep));
  }

  void _advance(double dt) {
    // Cropping holds the page still, and so does another screen over it.
    if (_cropping ||
        _covered ||
        _pendingTurn != null ||
        _view.currentState == null ||
        (_pieces != null && _pieces!.documentAt(_pieceIndex) == null)) {
      return;
    }
    if (!_autoTurns) {
      final move = _opts.scrollMove.fraction;
      if (move != null) return _advanceInSteps(dt, move);
      if (_view.currentState?.scrollBy(
            dt / _screenSeconds,
            onward: _scrollsOn,
          ) ??
          true) {
        return;
      }
      return _reachedEnd();
    }
    // Turned by hand: this page gets its full time.
    if (_page != _timedPage) _restartPageTimer();
    final count = _view.currentState!.pageCount;
    if (_scrollsOn &&
        _twoUp &&
        _page == count - 1 &&
        _pieceIndex >= 0 &&
        GeneralSettings.shared.flip != FlipScores.off) {
      final next = _adjacent(_pieceIndex, 1);
      if (next < _pieces!.scores.length && _pieces!.documentAt(next) == null) {
        _pieces!.prioritize(next);
        return;
      }
    }
    _pageElapsed += dt;
    _showCountdown();
    if (_pageElapsed < _pageBudget) return;
    final lastSpread =
        _page + (_spreadTurns ? 2 : 1) >
        _turnLimit(count, continuePlaying: _scrollsOn);
    if (lastSpread && !_turnStaysOnPage(count)) return _reachedEnd();
    _view.currentState?.step(1);
    _restartPageTimer();
  }

  /// On the last spread, a turn still has some of the page to show: the
  /// rest of a tall page, or a half-page turn's stop at the split (with
  /// the next piece's top under it), as a turn by hand would.
  bool _turnStaysOnPage(int count) {
    if (!_halfView) return _view.currentState?.moreOnPage ?? false;
    if (!_opts.scrollNext) return false;
    final t = halfTurn(
      _page,
      half: _half,
      dir: 1,
      count: count,
      stopsAt: _atSplits ? _marks.stopsAt : null,
      nextPiece: !_audioHoldsScore && _hasNeighbour(1),
    );
    return t != null;
  }

  /// "Each move" set: waits, then moves [fraction] of a screen. The wait
  /// matches the move before it (a move cut short at a page top waits
  /// less), so the speed stays [_screenSeconds] a screen.
  void _advanceInSteps(double dt, double fraction) {
    // Dragged: the wait starts over where the pages come to rest.
    if (_view.currentState?.dragged ?? false) {
      _pageElapsed = 0;
      return;
    }
    _pageElapsed += dt;
    if (_pageElapsed < _screenSeconds * (_lastMove ?? fraction)) return;
    _pageElapsed = 0;
    final moved = _view.currentState?.scrollMove(fraction, onward: _scrollsOn);
    if (moved == null) return _reachedEnd();
    _lastMove = moved;
  }

  void _restartPageTimer() {
    _timedPage = _page;
    _pageElapsed = 0;
    _pageExtra = 0;
    _showCountdown();
  }

  /// A turn by hand moved the music without leaving the page: what shows
  /// now gets its full time too.
  void _steppedByHand() {
    if (!_session.scrolling) return;
    _lastMove = null;
    _restartPageTimer();
  }

  void _showCountdown() => _turnCountdown.value = (
    progress: (_pageElapsed / _pageBudget).clamp(0.0, 1.0),
    left: (_pageBudget - _pageElapsed).ceil().clamp(0, 999),
  );

  /// "+5 s": more time on this page only.
  void _addTime() {
    _pageExtra += 5;
    _showCountdown();
  }

  @override
  void _stopAtEdge() {
    if (_session.scrolling) _stopScroll();
  }

  @override
  void _resumeTurns() {
    if (_session.scrolling) {
      _restartPageTimer();
      _startTicking();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final turns = [..._waitingTurns];
      _waitingTurns.clear();
      for (final dir in turns) {
        _view.currentState?.step(dir);
      }
    });
  }

  void _reachedEnd() {
    _stopTicking();
    final hasNext =
        _pieceIndex >= 0 && _pieceIndex + 1 < _pieces!.scores.length;
    if (!_opts.scrollNext || !hasNext) {
      _stopScroll();
      return _showToast(
        _autoTurns
            ? context.l10n.readerEndAutoTurn
            : context.l10n.readerEndScrolling,
      );
    }
    // On into the next piece at once, as onto a page: a timed turn has
    // given the last page its time, and scrolling has reached its end.
    // Arrived, it goes on there ([_PieceSwitch._moveToPiece]).
    final from = _pieceIndex;
    _turnPastEnd(1);
    // Held on this score (audio set to stay): stopped here.
    if (_pieceIndex == from && _pendingTurn == null) _stopScroll();
  }

  /// Slower (+1 s) or faster (-1 s) a page or a screen, from the transport.
  void _scrollSpeed(int delta) {
    setState(() {
      if (_autoTurns) {
        _opts.pageSeconds = (_opts.pageSeconds + delta).clamp(2, 120);
        _showCountdown();
      } else if (_opts.reflow) {
        _opts.reflowSeconds = (_opts.reflowSeconds + delta).clamp(5, 60);
      } else {
        _opts.scrollSeconds = (_opts.scrollSeconds + delta).clamp(5, 60);
      }
    });
    _saveDisplay();
  }
}
