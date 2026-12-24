part of 'reader_screen.dart';

/// Reflow in [ReaderScreen]: its top bar ([ReflowBar]), the zoom, and Exit
/// back to the view it was entered from.
extension _Reflow on _ReaderScreenState {
  Widget _reflowBar() => ReflowBar(
    title: _score.title,
    zoom: _opts.reflowZoom,
    onExit: _exitReflow,
    onEdit: _editZones,
    onZoom: _reflowZoomed,
    search: _marks.zoneSearch,
  );

  /// A new zoom from the bar or a pinch. Saved with the preferences when
  /// the reader closes, not on every step of a pinch.
  void _reflowZoomed(double zoom) =>
      _update(() => _opts.reflowZoom = zoom.clamp(1, 3));

  void _exitReflow() {
    if (_session.scrolling) _stopScroll();
    final from = _opts.reflowFrom;
    _opts.view = from == ViewMode.reflow ? ViewMode.pages : from;
    _changedDisplay();
  }
}
