part of 'reader_screen.dart';

/// Page position and turning for [ReaderScreen]: the page pill, the
/// first/last page toast and, in a setlist, turning past the end into the
/// neighbouring piece (the first turn shows "Up next", the second opens it).
mixin _PageTurns on State<ReaderScreen> {
  int _page = 0;

  /// Direction of the last turn (for the page animation).
  int _direction = 0;
  bool _pill = false;
  String? _toast;
  Timer? _pillTimer;
  Timer? _toastTimer;

  /// Direction of a turn past the first/last page waiting for a second turn
  /// to open the neighbouring setlist piece ("Up next" card shown).
  int? _pastEnd;

  bool get _twoUp;
  bool get _controls;
  ReaderPrefs get _prefs;

  void _disposeTurns() {
    _pillTimer?.cancel();
    _toastTimer?.cancel();
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(
      const Duration(milliseconds: 1600),
      () => setState(() => _toast = null),
    );
  }

  void _flashPill() {
    if (_controls || !_prefs.pagePill || _prefs.alwaysShowSeek) return;
    _pillTimer?.cancel();
    setState(() => _pill = true);
    _pillTimer = Timer(
      const Duration(milliseconds: 1300),
      () => setState(() => _pill = false),
    );
  }

  void _turn(int dir, int count) {
    // Turning back from "Up next" just closes it.
    if (_pastEnd != null && _pastEnd != dir) {
      return setState(() => _pastEnd = null);
    }
    final step = _twoUp ? 2 : 1;
    final target = _page + dir * step;
    if (target < 0 || target >= count) return _turnPastEnd(dir);
    setState(() {
      _page = target;
      _direction = dir;
      _pastEnd = null;
    });
    _flashPill();
  }

  /// The piece before/after this one in the setlist, if any.
  Score? _neighbour(int dir) {
    final l = widget.setlist;
    if (l == null) return null;
    final i = setlistIndex(l, widget.score) + dir;
    return i >= 0 && i < l.scoreIds.length ? l.scores[i] : null;
  }

  /// A turn past the first/last page: outside a setlist (or at its ends) a
  /// toast; otherwise "Up next", then the neighbouring piece.
  void _turnPastEnd(int dir) {
    final next = _neighbour(dir);
    if (next == null) {
      setState(() => _pastEnd = null);
      return _showToast(dir > 0 ? 'Last page' : 'First page');
    }
    if (_pastEnd == dir) return _openNeighbour(dir);
    setState(() => _pastEnd = dir);
  }

  void _openNeighbour(int dir) {
    final next = _neighbour(dir);
    if (next != null) replaceReader(context, next, setlist: widget.setlist);
  }
}
