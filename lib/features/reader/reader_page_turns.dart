part of 'reader_screen.dart';

/// Page position and turning for [ReaderScreen]: the first/last page
/// toast, the piece pill and, in a setlist, turning past the end straight
/// into the neighbouring piece.
mixin _PageTurns on State<ReaderScreen>, _SetlistPages {
  /// The open score as the library has it now (its details may have been
  /// edited since it opened).
  Score get _score => Library.shared.tryById(widget.score.id) ?? widget.score;

  int _page = 0;

  /// Direction of the last turn (for the page animation).
  int _direction = 0;
  String? _toast;
  Timer? _toastTimer;

  /// The piece pill in the corner, shown for a moment after turning into
  /// this piece from the previous one in a setlist.
  bool _piecePill = false;
  Timer? _pieceTimer;

  ReaderPrefs get _prefs;

  /// After every page turn (records audio page cues).
  void _pageTurned();

  void _disposeTurns() {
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
    _pieceTimer = Timer(shown, () => setState(() => _piecePill = false));
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(
      const Duration(milliseconds: 1600),
      () => setState(() => _toast = null),
    );
  }

  void _turn(int dir, int count) {
    // Page advance: two-up turns a whole spread unless set to single pages.
    final step = _twoUp && GeneralSettings.shared.advance != PageAdvance.single
        ? 2
        : 1;
    final target = _page + dir * step;
    if (target < 0 || target >= count) return _turnPastEnd(dir);
    setState(() {
      _page = target;
      _direction = dir;
    });
    _pageTurned();
  }

  /// A turn past the first/last page: in a setlist it opens the previous /
  /// next piece; outside one (or at the setlist's ends) it shows a toast.
  /// A setlist piece opens on the page next to this one: the previous
  /// piece on its last page. [swiped]: the swipe already brought it in.
  void _turnPastEnd(int dir, {bool swiped = false}) {
    final l10n = context.l10n;
    final edge = dir > 0 ? l10n.readerLastPage : l10n.readerFirstPage;
    final flip = GeneralSettings.shared.flip;
    if (flip == FlipScores.off) return _showToast(edge);
    final l = widget.setlist;
    if (l == null) {
      // Flip through the library, A–Z by title.
      if (flip != FlipScores.library) return _showToast(edge);
      final all = [...Library.shared.scores]
        ..sort((a, b) => a.title.compareTo(b.title));
      final i = all.indexWhere((s) => s.id == widget.score.id) + dir;
      if (i < 0 || i >= all.length) return _showToast(edge);
      return replaceReader(context, all[i], continuing: true);
    }
    final i = _pieceIndex + dir;
    if (_pieceIndex < 0 || i < 0 || i >= _pieces!.scores.length) {
      return _showToast(edge);
    }
    _openPiece(i, page: dir > 0 ? 0 : -1, direction: dir, swiped: swiped);
  }
}
