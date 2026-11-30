part of 'reader_screen.dart';

/// Page position and turning for [ReaderScreen]: the page pill, the
/// first/last page toast and, in a setlist, turning past the end straight
/// into the neighbouring piece.
mixin _PageTurns on State<ReaderScreen> {
  int _page = 0;

  /// Direction of the last turn (for the page animation).
  int _direction = 0;
  bool _pill = false;
  String? _toast;
  Timer? _pillTimer;
  Timer? _toastTimer;

  /// The piece pill beside the page pill, shown for a moment after turning
  /// into this piece from the previous one in a setlist.
  bool _piecePill = false;
  Timer? _pieceTimer;

  bool get _twoUp;
  bool get _controls;
  ReaderPrefs get _prefs;
  bool get _performing;

  /// After every page turn (records audio page cues).
  void _pageTurned();

  void _disposeTurns() {
    _pillTimer?.cancel();
    _toastTimer?.cancel();
    _pieceTimer?.cancel();
  }

  /// After a turn into this piece: name it (and its page) for a moment,
  /// so the performer knows they've landed in the right piece. Nothing
  /// else appears over the music.
  void _announceArrival() {
    const shown = Duration(milliseconds: 1800);
    _pieceTimer?.cancel();
    setState(() => _piecePill = true);
    _pieceTimer = Timer(shown, () => setState(() => _piecePill = false));
    _flashPill(shown);
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(
      const Duration(milliseconds: 1600),
      () => setState(() => _toast = null),
    );
  }

  void _flashPill([Duration shown = const Duration(milliseconds: 1300)]) {
    if (_controls || !_prefs.pagePill || _prefs.alwaysShowSeek) return;
    _pillTimer?.cancel();
    setState(() => _pill = true);
    _pillTimer = Timer(shown, () => setState(() => _pill = false));
  }

  void _turn(int dir, int count) {
    final step = _twoUp ? 2 : 1;
    final target = _page + dir * step;
    if (target < 0 || target >= count) return _turnPastEnd(dir);
    setState(() {
      _page = target;
      _direction = dir;
    });
    _pageTurned();
    _flashPill();
  }

  /// A turn past the first/last page: in a setlist it opens the previous /
  /// next piece; outside one (or at the setlist's ends) it shows a toast.
  void _turnPastEnd(int dir) {
    final l = widget.setlist;
    final i = l == null ? -1 : setlistIndex(l, widget.score) + dir;
    if (l == null || i < 0 || i >= l.scoreIds.length) {
      return _showToast(dir > 0 ? 'Last page' : 'First page');
    }
    replaceReader(
      context,
      l.scores[i],
      setlist: l,
      continuing: true,
      perform: _performing,
    );
  }
}
