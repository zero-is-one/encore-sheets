part of 'reader_screen.dart';

/// Links and on-page buttons in [ReaderScreen]: everything drawn over a
/// page (pasted music, ink, the PDF's own links, link circles, buttons,
/// the Buttons editor's taps, crop, Find and markup),
/// following a link, the pedal and key actions that step through links
/// and buttons, and the panel's own calls.
extension _ActionButtons on _ReaderScreenState {
  /// Opens the Buttons editor, with [select] (a [JumpLink] or a
  /// [PageButton]) chosen in it, its card beside [beside] on screen. With
  /// [write] the button's note is ready to type in.
  void _openActionButtons({
    Object? select,
    Offset? beside,
    bool write = false,
  }) {
    // Here by a mark held on the page, which may be stray: it only says so.
    // The Tools menu asks for the passcode.
    if (Restrictions.shared.locksTool(LockedTool.actionButtons)) {
      return _showToast(context.l10n.readerAnnotationsLocked);
    }
    if (_cleanPage()) return;
    _cancelWait();
    // Its Undo would change the pages being edited.
    hideToastAbout(pagesToast(pdfOwner(_current).id));
    _update(() {
      _closeEditor();
      _note = null;
      _editor = ActionButtonsEditor(_marks, metronome: _practice.metronome)
        ..pointer = beside;
      switch (select) {
        case final JumpLink l:
          _editor!.selectLink(l);
        case final PageButton b:
          _editor!.selectButton(b, write: write);
      }
      _controls = false;
      _pop = null;
    });
  }

  /// A mark held while reading: edit it, unless the page is locked for
  /// performing.
  void _holdMark(Object mark) {
    if (_session.performing) return _showToast(context.l10n.readerUnlockHint);
    _openActionButtons(select: mark);
  }

  /// The pages showing now (0-based): two in a spread, or half-way
  /// through a half-page turn. Those other devices show beside this one
  /// (Ensemble spread) count too: turns go past them.
  Set<int> get _visiblePages => {
    _page,
    if ((_twoUp || _half) && _page + 1 < _pageCount) _page + 1,
    if (Ensemble.shared.leadsSpread && !_opts.continuous && !_opts.reflow)
      for (final side in Ensemble.shared.spreadSides)
        if (_page + side case final p when p >= 0 && p < _pageCount) p,
  };

  /// Follows [l]: to its landing (near the top of the screen), or back to
  /// its start with [back]. Automatic scrolling holds for a moment; the
  /// landing flashes and a Back pill shows.
  void _jump(JumpLink l, {bool back = false}) {
    final to = (back ? l.from : l.to).clamp(0, _pageCount - 1);
    // A fraction of the whole page: down what the crop leaves of it.
    final y = back ? l.at.dy : l.landing.dy;
    final crop = _shownCrop(to).rect;
    final fy = crop == null
        ? y
        : ((y - crop.top) / math.max(0.01, crop.height)).clamp(0.0, 1.0);
    final from = _page;
    _pauseScrollBriefly();
    _goTo(to);
    _view.currentState?.showPoint(to, fy, jump: true);
    if (!back) _flashMark(l);
    _showBack(from);
  }

  /// Jump or turn, next link and previous link (keys, pedals, MIDI).
  void _linkAction(ReaderAction a) {
    final l10n = context.l10n;
    final links = _marks.links;
    final visible = _visiblePages;
    final back = a == ReaderAction.previousLink;
    if (_onMissingPiece) return _step(back ? -1 : 1);
    final take = switch (a) {
      ReaderAction.jumpOrTurn => jumpOrTurn,
      ReaderAction.nextLink => nextLink,
      _ => previousLink,
    };
    final step = take(links, _linkRun, visible, pages: _pageCount);
    final l = step.link;
    if (l == null) return _view.currentState?.step(back ? -1 : 1);
    _jump(l, back: step.back);
    if (step.edge) {
      _showToast(
        back ? l10n.readerFirstLinkReached : l10n.readerLastLinkReached,
      );
    }
  }

  /// Next or previous button on the pages showing (pedals): runs it and
  /// flashes it. While the button it last ran is waiting to act, either
  /// one calls that off instead, as a second tap would.
  void _buttonStep(int dir) {
    final visible = _visiblePages;
    final here =
        [
          for (final b in _marks.buttons)
            if (visible.contains(b.page)) b,
        ]..sort(
          (a, b) => a.page != b.page
              ? a.page - b.page
              : a.at.dy != b.at.dy
              ? a.at.dy.compareTo(b.at.dy)
              : a.at.dx.compareTo(b.at.dx),
        );
    if (here.isEmpty) return _showToast(context.l10n.readerNoButtonsHere);
    if (_waiting.button case final w?
        when _buttonCursor >= 0 && here.indexOf(w) == _buttonCursor) {
      return _runButton(w);
    }
    final i = _buttonCursor < 0 && dir < 0
        ? here.length - 1
        : (_buttonCursor + dir) % here.length;
    _buttonCursor = i;
    final b = here[i];
    _flashMark(b);
    _runButton(b);
  }

  /// The panel's "give this size to": this score's links, the setlist's,
  /// or every score's.
  void _applyLinkSize(double size, SizeScope scope) {
    final l10n = context.l10n;
    final ids = switch (scope) {
      SizeScope.score => [_current.id],
      SizeScope.setlist => _setlist?.scoreIds ?? [_current.id],
      SizeScope.everywhere => [for (final s in Library.shared.scores) s.id],
    };
    var n = 0;
    for (final id in ids.toSet()) {
      final m = ScoreMarks.of(id);
      if (m.links.isEmpty) continue;
      for (final l in m.links) {
        l.size = size;
      }
      n += m.links.length;
      m.changed();
    }
    _showToast(l10n.marksSizeApplied(n));
  }

  /// A tap on page [i] at [at] (page fractions) while a jump is placed.
  void _tapPage(int i, Offset at) => _placed(_editor?.tapPage(i, at));

  /// Picked in the menu on an empty spot: placed there.
  void _placeAtSpot(MarkChoice c) =>
      _placed(_editor?.placeAtSpot(c, context.l10n));

  /// Picked under the selected mark's Change.
  void _changeMark(MarkChoice c) => _placed(_editor?.changeTo(c, context.l10n));

  /// Says where a jump just finished goes.
  void _placed(JumpLink? done) {
    if (done == null) return;
    _showToast(context.l10n.marksLinkPlaced(done.from + 1, done.to + 1));
  }

  /// Choosing where a link lands in a wide landscape window: both pages
  /// side by side instead of turning between them.
  bool _sideBySide(ActionButtonsEditor e) =>
      e.placing == Placing.linkLanding &&
      e.linkStart != null &&
      LandingPicker.fits(MediaQuery.sizeOf(context));

  /// The start's page and the landing page side by side, below the
  /// placing bar and its page strip.
  Widget _landingPicker(
    ActionButtonsEditor e,
    PdfDocument document,
    EdgeInsets safe,
  ) => ColoredBox(
    color: EncoreColors.night,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        24 + safe.left,
        196 + safe.top,
        24 + safe.right,
        16 + safe.bottom,
      ),
      child: LandingPicker(
        document: document,
        scoreId: _ink.id,
        start: e.linkStart!,
        landingPage: e.landingPage.clamp(0, document.pages.length - 1),
        color: e.target?.color ?? nextLinkColor(_marks.links.length),
        onPlace: _tapPage,
      ),
    ),
  );

  /// Page [i]'s lines of music as fractions of the page as shown (its
  /// crop), for snapping its split; null while they aren't known.
  PageLineSpans? _splitLines(PdfDocument document, int i) {
    final found = _lines.of(document, i);
    if (found == null) return null;
    final crop = _shownCrop(i).rect;
    final from = crop?.top ?? 0;
    final span = crop?.height ?? 1;
    if (span <= 0) return const [];
    double y(double f) => (f - from) / span;
    return [
      for (final r in found)
        if (r.bottom > from && r.top < from + span)
          (top: y(r.top), bottom: y(r.bottom)),
    ];
  }

  /// The split menu's Turn off Stop at splits: the display mode in use
  /// stops turning by halves.
  void _stopAtSplitsOff() {
    _opts.halfTurns = false;
    _changedDisplay();
  }

  /// Everything drawn over page [i] (0-based).
  Widget _pageOverlay(int i, PdfDocument document) {
    final current = i == _page || (_twoUp && i == _page + 1);
    final e = _editor;
    final tone = _opts.paper.inkTone;
    _annotation.tone = tone;
    return Stack(
      fit: StackFit.expand,
      children: [
        PastedMusicLayer(
          marks: _marks,
          document: document,
          page: i,
          paper: _opts.paper.color,
        ),
        // Presenting a clean page by mirroring: the music only. (A second
        // screen shows its own clean page; this one keeps the markings.)
        if (!Presenter.shared.hidesMarkings)
          InkLayer(
            ink: _ink,
            page: i,
            session: _annotating ? _annotation : null,
            tone: tone,
          ),
        // The PDF's own links; not while marking up, editing or cropping.
        if (!_annotating && e == null && _crop == null)
          PdfLinksLayer(
            document: document,
            page: i,
            onPage: (p) {
              if (p >= 0 && p < document.pages.length) _jumpTo(p);
            },
            onUrl: _openUrl,
          ),
        if (e != null)
          IgnorePointer(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.2)),
          ),
        // Editing: a tap on an empty spot opens the menu there. Under the
        // marks, which take their own taps.
        if (e != null) SpotCatcher(onSpot: (at) => e.tapSpot(i, at)),
        if (!Presenter.shared.hidesMarkings)
          PageMarksLayer(
            marks: _marks,
            page: i,
            // The split line, where turns stop: with Turn by Page splits, and
            // not half-way through a turn.
            halfPage:
                _atSplits &&
                (_halfView && !_half || _layout(_marks).halfTurns) &&
                !_annotating,
            zoom: _view.currentState?.zoom,
            night: _opts.paper == Paper.night,
            editor: e,
            onJump: _jump,
            onButton: _runButton,
            waiting: _waiting,
            onHold: _annotating ? null : _holdMark,
            flash: _flash,
            chrome: _chromeTick,
            splitShown: () => _controls && !_session.performing,
            pageCount: document.pages.length,
            lines: () => _splitLines(document, i),
            onSplitsOff: _stopAtSplitsOff,
          ),
        // Picking a jump changes only the editor, not the reader: the
        // catcher for the next tap listens to it.
        if (e != null)
          ListenableBuilder(
            listenable: e,
            builder: (context, _) => e.placing == Placing.nothing
                ? const SizedBox.shrink()
                : PlacingTapCatcher(onPlace: (at) => _tapPage(i, at)),
          ),
        if (_crop case final c? when current)
          c.page == i
              ? CropHandles(draft: c)
              : CropOtherPage(onSelect: () => _selectCropPage(i)),
        if (_hit case final h?
            when h.page == i && (h.piece == null || h.piece == _pieceIndex))
          FindOutline(hit: h),
        if (_annotating)
          AnnotationCanvas(
            session: _annotation,
            ink: _ink,
            marks: _marks,
            page: i,
            onMessage: _showToast,
          ),
        if (_undone case (:final page, :final spot?) when page == i)
          UndoOutline(key: ValueKey(_undone), spot: spot),
      ],
    );
  }
}
