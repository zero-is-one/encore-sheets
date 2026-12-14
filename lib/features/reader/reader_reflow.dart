part of 'reader_screen.dart';

/// Reflow in [ReaderScreen]: its top bar ([ReflowBar]), the zoom, Page or
/// Scroll, Scroll mode's speed and pause, and Exit back to the view it was
/// entered from.
extension _Reflow on _ReaderScreenState {
  /// Scroll mode, paused: the bars stay up until it runs again.
  bool get _reflowPaused =>
      _opts.reflow && _opts.reflowScroll && !_session.scrolling;

  Widget _reflowBar() => ReflowBar(
    title: _score.title,
    zoom: _opts.reflowZoom,
    scroll: _opts.reflowScroll,
    onExit: _exitReflow,
    onEdit: _editZones,
    onZoom: _reflowZoomed,
    search: _marks.zoneSearch,
    onScroll: (on) {
      if (_session.scrolling) _stopScroll();
      _opts.reflowScroll = on;
      _changedDisplay();
    },
  );

  /// A new zoom from the bar or a pinch. Saved with the preferences when
  /// the reader closes, not on every step of a pinch.
  void _reflowZoomed(double zoom) =>
      _update(() => _opts.reflowZoom = zoom.clamp(1, 3));

  /// Scroll mode: an edge tap, pedal or key, faster ([dir] 1) or slower.
  void _reflowSpeed(int dir) {
    _update(() => _opts.reflowSpeed = nextSpeed(_opts.reflowSpeed, dir));
    _showToast(context.l10n.reflowSpeed(_opts.reflowSpeed + 1));
  }

  /// Scroll mode: a centre tap pauses or resumes; the bars show while it's
  /// paused.
  void _reflowPlayPause() {
    _session.scrolling ? _stopScroll() : _startScroll();
    _update(() {
      _controls = !_session.scrolling;
      _transport = false;
    });
  }

  void _exitReflow() {
    if (_session.scrolling) _stopScroll();
    final from = _opts.reflowFrom;
    _opts.view = from == ViewMode.reflow ? ViewMode.pages : from;
    _changedDisplay();
  }
}
