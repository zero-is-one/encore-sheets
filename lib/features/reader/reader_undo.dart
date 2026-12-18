part of 'reader_screen.dart';

/// Undo and redo go to the page they change when it isn't showing, so the
/// change is seen, with the Back pill to return. Several in a row keep the
/// pill on the page they started from.
extension _UndoFollow on _ReaderScreenState {
  /// Shows [change]; returns whether the reader had to move for it.
  bool _followUndo(InkChange change) {
    if (!mounted) return false;
    final page = change.page;
    final landed = _undoLanded;
    final again = _backTo != null && landed != null && _showsPage(landed);
    if (_showsPage(page)) {
      // Still undoing: the way back stays a little longer.
      if (again) _hideBackLater();
      return false;
    }
    final start = again ? _backTo! : _page;
    _pauseScrollBriefly();
    _goTo(page);
    if (change.spot case final spot?) {
      _view.currentState?.showSpot(page, spot);
    }
    _undoneTimer?.cancel();
    _undoneTimer = Timer(UndoOutline.shown, () {
      if (mounted) _update(() => _undone = null);
    });
    _update(() => _undone = change);
    // Back where it started: nowhere to return to.
    if (_scrollMode ? start == page : _showsPage(start)) {
      _backTimer?.cancel();
      _update(() => _backTo = null);
      return true;
    }
    _showBack(start);
    _undoLanded = page;
    return true;
  }

  /// Whether [page] is on screen: either page of a spread, or in Scroll
  /// any part of it. The facing page another device shows (Ensemble
  /// spread) counts too.
  bool _showsPage(int page) {
    if (page == _page || page >= _pageCount) return true;
    if (_scrollMode) return _view.currentState?.pageOnScreen(page) ?? true;
    return _visiblePages.contains(page) || _alignSpread(page) == _page;
  }
}
