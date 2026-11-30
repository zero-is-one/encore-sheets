part of 'reader_screen.dart';

/// Automatic scrolling for [ReaderScreen]: started from the transport the
/// button beside the seek bar opens (or a bound key), it switches to
/// continuous scrolling and moves a screen every
/// [DisplayOptions.scrollSeconds]. At the end of the score it stops, or in
/// a setlist (with "Continue to next setlist piece") turns into the next
/// piece after 4 seconds. The transport shows with the seek bar; nothing
/// shows over the music when the controls are hidden.
mixin _Autoscroll on State<ReaderScreen>, _PageTurns, _DisplayOptions {
  Timer? _scrollTick;
  Timer? _nextPiece;

  /// The transport (by the seek bar) is open.
  bool _transport = false;

  GlobalKey<ScoreViewState> get _view;

  static const _tick = Duration(milliseconds: 50);

  void _disposeAutoscroll() {
    _scrollTick?.cancel();
    _nextPiece?.cancel();
  }

  void _toggleScroll() => _opts.scrolling ? _stopScroll() : _startScroll();

  void _startScroll() {
    setState(() {
      _opts
        ..continuous = true
        ..scrolling = true;
      _display = false;
      _transport = true;
    });
    _scrollTick?.cancel();
    _scrollTick = Timer.periodic(_tick, (_) {
      final step = _tick.inMilliseconds / 1000 / _opts.scrollSeconds;
      if (_view.currentState?.scrollBy(step) ?? true) return;
      _reachedEnd();
    });
  }

  void _stopScroll() {
    _scrollTick?.cancel();
    _nextPiece?.cancel();
    setState(() => _opts.scrolling = false);
  }

  void _reachedEnd() {
    _scrollTick?.cancel();
    final l = widget.setlist;
    final hasNext =
        l != null && setlistIndex(l, widget.score) < l.scoreIds.length - 1;
    if (!_opts.scrollNext || !hasNext) {
      _stopScroll();
      return _showToast('End of score · scrolling stopped');
    }
    _showToast('Next piece in 4 s');
    _nextPiece = Timer(const Duration(seconds: 4), () => _turnPastEnd(1));
  }

  /// Slower (+1 s a screen) or faster (-1 s), from the pill.
  void _scrollSpeed(int delta) => setState(
    () => _opts.scrollSeconds = (_opts.scrollSeconds + delta).clamp(5, 60),
  );
}
