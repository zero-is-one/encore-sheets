part of 'reader_screen.dart';

/// Automatic page turns and scrolling for [ReaderScreen], started from the
/// transport the button beside the seek bar opens (or a bound key). It
/// follows the view and never changes it:
///
/// - Paged: turns a page every [DisplayOptions.pageSeconds]. A countdown
///   ([_turnCountdown]) fills toward the next turn; "+5 s" buys time for
///   this page only; turning by hand (touch, pedal, key) restarts the
///   timer.
/// - Scroll: glides on a screen every [DisplayOptions.scrollSeconds]; with
///   "Each move" ([DisplayOptions.scrollMove]) it moves that share of a
///   screen, then pauses, at the same speed.
/// - Reflow, Page mode: turns half a screen every half of
///   [DisplayOptions.scrollSeconds]. Scroll mode: moves on continuously at
///   [DisplayOptions.reflowSpeed].
///
/// At the end of the score it stops, or in a setlist (with "Continue to
/// next setlist piece") turns into the next piece. Nothing shows over the
/// music when the controls are hidden.
mixin _Autoscroll on State<ReaderScreen>, _PageTurns, _DisplayOptions {
  Timer? _scrollTick;
  Timer? _nextPiece;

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

  static const _tick = Duration(milliseconds: 50);

  void _disposeAutoscroll() {
    _scrollTick?.cancel();
    _nextPiece?.cancel();
    _turnCountdown.dispose();
  }

  /// Auto-advance turns pages (the view isn't a scrolling one).
  bool get _autoTurns => !_scrollMode;

  double get _pageBudget => _opts.pageSeconds + _pageExtra;

  /// Reflow in Scroll mode, and its seconds per screen.
  bool get _reflowScrolls => _opts.reflow && _opts.reflowScroll;
  double get _reflowSeconds =>
      reflowSpeeds[_opts.reflowSpeed.clamp(0, reflowSpeeds.length - 1)];

  void _toggleScroll() => _session.scrolling ? _stopScroll() : _startScroll();

  void _startScroll() {
    setState(() {
      _session.scrolling = true;
      _display = false;
      _transport = true;
    });
    _lastMove = null;
    _restartPageTimer();
    _scrollTick?.cancel();
    _scrollTick = Timer.periodic(_tick, (_) => _advance());
  }

  void _stopScroll() {
    _scrollTick?.cancel();
    _nextPiece?.cancel();
    _restartPageTimer();
    setState(() => _session.scrolling = false);
  }

  /// A jump: automatic scrolling holds while the page moves there, then
  /// carries on from the landing.
  void _pauseScrollBriefly() {
    if (!_session.scrolling) return;
    _scrollTick?.cancel();
    _scrollTick = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || !_session.scrolling) return;
      _restartPageTimer();
      _scrollTick = Timer.periodic(_tick, (_) => _advance());
    });
  }

  void _advance() {
    final dt = _tick.inMilliseconds / 1000;
    if (_opts.reflow && !_opts.reflowScroll) {
      _pageElapsed += dt;
      if (_pageElapsed < _opts.scrollSeconds / 2) return;
      _pageElapsed = 0;
      if (_view.currentState?.turnReflow() ?? true) return;
      return _reachedEnd();
    }
    if (!_autoTurns) {
      final move = _opts.scrollMove.fraction;
      if (move != null && !_opts.reflow) return _advanceInSteps(dt, move);
      final seconds = _reflowScrolls ? _reflowSeconds : _opts.scrollSeconds;
      if (_view.currentState?.scrollBy(dt / seconds) ?? true) {
        return;
      }
      return _reachedEnd();
    }
    // Turned by hand: this page gets its full time.
    if (_page != _timedPage) _restartPageTimer();
    _pageElapsed += dt;
    _showCountdown();
    if (_pageElapsed < _pageBudget) return;
    final count = _view.currentState?.pageCount ?? 0;
    if (_page + (_twoUp ? 2 : 1) >= count) return _reachedEnd();
    _view.currentState?.step(1);
    _restartPageTimer();
  }

  /// Scroll view, "Each move" set: waits, then moves [fraction] of a
  /// screen. The wait matches the move before it (a move cut short at a
  /// page top waits less), so the speed stays [DisplayOptions.scrollSeconds]
  /// a screen.
  void _advanceInSteps(double dt, double fraction) {
    _pageElapsed += dt;
    if (_pageElapsed < _opts.scrollSeconds * (_lastMove ?? fraction)) return;
    _pageElapsed = 0;
    final moved = _view.currentState?.scrollMove(fraction);
    if (moved == null) return _reachedEnd();
    _lastMove = moved;
  }

  void _restartPageTimer() {
    _timedPage = _page;
    _pageElapsed = 0;
    _pageExtra = 0;
    _showCountdown();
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

  void _reachedEnd() {
    _scrollTick?.cancel();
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
    // A timed turn has already given the last page its time.
    if (_autoTurns) return _turnPastEnd(1);
    _showToast(context.l10n.readerNextPieceIn(4));
    _nextPiece = Timer(const Duration(seconds: 4), () => _turnPastEnd(1));
  }

  /// Slower (+1 s) or faster (-1 s) a page or a screen, from the transport.
  void _scrollSpeed(int delta) => setState(() {
    if (_autoTurns) {
      _opts.pageSeconds = (_opts.pageSeconds + delta).clamp(2, 120);
      _showCountdown();
    } else if (_reflowScrolls) {
      _opts.reflowSpeed = nextSpeed(_opts.reflowSpeed, -delta);
    } else {
      _opts.scrollSeconds = (_opts.scrollSeconds + delta).clamp(5, 60);
    }
  });
}
