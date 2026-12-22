part of 'reader_screen.dart';

/// Leading an Ensemble spread: another device shows the page beside this
/// one, drawn here, and its turns and taps on links and buttons come here.
extension _LeadsSpread on _ReaderScreenState {
  /// A follower became the facing page, or no longer is: turns go another
  /// way from here, and one half-way through is over. After the frame, as
  /// the session can change while others build.
  void _spreadChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final leads = Ensemble.shared.leadsSpread;
      if (!mounted || leads == _ledSpread) return;
      _ledSpread = leads;
      _update(() => _half = false);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Leading: a spread follower turned its page, perhaps with a pedal set
  /// to a link action ("Jump or turn"): whether there's a link to follow is
  /// known here.
  void _followerTurned(int dir, String? action) {
    if (!mounted) return;
    final asked = ReaderAction.values.asNameMap()[action];
    _onAction(
      linkActions.contains(asked)
          ? asked!
          : dir > 0
          ? ReaderAction.next
          : ReaderAction.previous,
    );
  }

  /// Leading: a spread follower tapped [at] on page [page], where it shows
  /// a link or button.
  void _followerTapped(int page, Offset at) {
    if (!mounted) return;
    final shown = _spreadPageAt(page);
    if (shown == null) return;
    final (:index, :document, page: p, :marks, ink: _) = shown;
    final aspect = _aspectOf(document, marks, p, cropped: false);
    final links = [
      for (final l in marks.links)
        if (l.from == p) l,
    ];
    final buttons = [
      for (final b in marks.buttons)
        if (b.page == p) b,
    ];
    final hit = hitMark(
      [for (final l in links) l.at, for (final b in buttons) b.at],
      at,
      aspect,
    );
    if (hit == null) return;
    void run() => hit < links.length
        ? _jump(links[hit])
        : _runButton(buttons[hit - links.length]);
    // On the neighbouring piece's page: on into it, then run it there.
    if (index != _pieceIndex) return _intoPiece(index, p, run);
    run();
  }

  /// Page [page] of this score as a spread follower shows it; past its
  /// ends, in a setlist, the neighbouring piece's page there, as in one
  /// long score ([_bridgesOn]). Null past those.
  ({int index, PdfDocument document, int page, ScoreMarks marks, ScoreInk ink})?
  _spreadPageAt(int page) {
    final doc = _shownDocument;
    if (doc == null) return null;
    final count = doc.pages.length;
    if (page >= 0 && page < count) {
      return (
        index: _pieceIndex,
        document: doc,
        page: page,
        marks: _marks,
        ink: _ink,
      );
    }
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return null;
    final index = _adjacent(i, page < 0 ? -1 : 1);
    if (!_bridgesOn(page < 0 ? index : i)) return null;
    final other = pieces.documentAt(index);
    if (other == null) return null;
    final at = page < 0 ? other.pages.length + page : page - count;
    if (at < 0 || at >= other.pages.length) return null;
    final id = pieces.scores[index].id;
    return (
      index: index,
      document: other,
      page: at,
      marks: ScoreMarks.of(id),
      ink: ScoreInk.of(id),
    );
  }

  /// Leading: page [page] for a spread follower, with its ink, links and
  /// buttons; past the score's ends in a setlist, the neighbouring
  /// piece's ([_spreadPageAt]). Null past those.
  Future<MirrorFrame?> _drawForSpread(int page) async {
    final shown = _spreadPageAt(page);
    if (shown == null) return null;
    final (index: _, :document, page: at, :marks, :ink) = shown;
    final p = document.pages[at];
    final png = await pageWithInk(p, ink, at, dpi: 110);
    return MirrorFrame(
      page: page,
      png: png,
      aspect: p.width / p.height,
      marks: [
        for (final l in marks.links)
          if (l.from == at)
            MirrorMark(at: l.at, label: l.label, color: l.color, button: false),
        for (final b in marks.buttons)
          if (b.page == at)
            MirrorMark(at: b.at, label: b.label, color: b.color, button: true),
      ],
    );
  }

  /// What a spread follower's page is drawn from, but for the ink: the
  /// document, and its marks; at the piece's ends the neighbouring one's
  /// too, which may open later. (Reflow's search for systems counts once,
  /// when it's done.)
  Object get _drawnKey => (
    _score.id,
    identityHashCode(_shownDocument),
    _marks.findingZones ? null : _marks.revision,
    _page == 0 ? _bridgedTo(-1) : null,
    _page + 1 == _shownDocument?.pages.length ? _bridgedTo(1) : null,
  );

  /// The document of the setlist piece [dir] steps to, while its page
  /// shares this one's spread ([_bridgesOn]).
  int? _bridgedTo(int dir) {
    final i = _pieceIndex;
    if (i < 0) return null;
    final other = _adjacent(i, dir);
    return _bridgesOn(dir < 0 ? other : i)
        ? identityHashCode(_pieces?.documentAt(other))
        : null;
  }
}
