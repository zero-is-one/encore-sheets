part of 'reader_screen.dart';

/// The controls over the score in [ReaderScreen]: top bar, popovers, seek
/// bar, corner pills, toast, the Back pill after a jump, the face-gesture
/// dot, and the bars of the on-page editors (buttons, crop, link pager).
extension _Chrome on _ReaderScreenState {
  List<Widget> _chrome(PdfDocument document, int count) {
    final safe = MediaQuery.paddingOf(context);
    final listOpen = switch (_pop) {
      ReaderPop.scores ||
      ReaderPop.setlists ||
      ReaderPop.search ||
      ReaderPop.tools => true,
      _ => false,
    };
    final editing = _editButtons || _crop != null;
    final showSeek =
        !_annotating &&
        !editing &&
        !listOpen &&
        (_controls || _prefs.alwaysShowSeek);
    final l10n = context.l10n;
    final setlistSeek = _setlistSeek(_page);
    final seek =
        setlistSeek ??
        SeekPages.score(
          document: document,
          page: _page,
          onSeek: _goTo,
          bookmarkAt: _marks.bookmarkAt,
        );
    return [
      SlideInControls(
        visible:
            (_controls || _reflowPaused) &&
            !_annotating &&
            !editing &&
            !_session.performing,
        from: const Offset(0, -1),
        top: 0,
        child: _opts.reflow
            ? _reflowBar()
            : ReaderTopBar(
                score: _score,
                setlist: widget.setlist,
                setlistSlot: _pieceSlot,
                openPop: _pop,
                onPop: _togglePop,
                onAnnotate: () => _onTool(ReaderTool.annotate),
                metronome: _practice.metronome,
                tools: _practice,
              ),
      ),
      if (_pop != null) ..._popovers(document, safe.top),
      SlideInControls(
        visible: showSeek && !_session.performing,
        from: const Offset(0, 1),
        bottom: 16 + safe.bottom,
        horizontal: 12,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                // Pages run left to right in every language.
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: SeekBar(
                    pages: seek,
                    // Through a whole setlist, spreads start afresh in each
                    // piece, so it seeks single pages.
                    twoUp: _twoUp && setlistSeek == null,
                    paper: _opts.paper,
                    onScrubbing: (on) => _scrubbing = on,
                    onGrid: () => _update(() => _grid = seek),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AutoscrollButton(
                paged: _autoTurns,
                running: _session.scrolling,
                open: _transport,
                onTap: () => _update(() => _transport = !_transport),
              ),
            ],
          ),
        ),
      ),
      // Built only while open, sized to itself in the corner.
      if (showSeek && _transport && !_session.performing)
        PositionedDirectional(
          end: 12,
          bottom: 16 + safe.bottom + 56,
          child: AutoscrollTransport(
            paged: _autoTurns,
            running: _session.scrolling,
            seconds: _autoTurns
                ? _opts.pageSeconds
                : _reflowScrolls
                ? _reflowSeconds.round()
                : _opts.scrollSeconds,
            countdown: _turnCountdown,
            next: _opts.scrollNext,
            onPlay: _toggleScroll,
            onSlower: () => _scrollSpeed(1),
            onFaster: () => _scrollSpeed(-1),
            onAddTime: _addTime,
            onNext: widget.setlist == null
                ? null
                : () {
                    _opts.scrollNext = !_opts.scrollNext;
                    _changedDisplay();
                  },
            onLock: () {
              _update(() {
                _session.performing = true;
                _transport = false;
              });
              _showToast(l10n.readerPageLocked);
            },
          ),
        ),
      PositionedDirectional(
        end: 16,
        // Above the seek bar while it shows.
        bottom:
            16 +
            safe.bottom +
            (showSeek && !_session.performing ? 60 : 0) +
            (showSeek && _transport ? 56 : 0),
        child: Row(
          spacing: 8,
          children: [
            ListenableBuilder(
              listenable: Presenter.shared,
              builder: (context, _) => Presenter.shared.display == null
                  ? const SizedBox.shrink()
                  : PresentingChip(
                      name: Presenter.shared.display!.label(context.l10n),
                    ),
            ),
            ListenableBuilder(
              listenable: FaceTurns.shared,
              builder: (context, _) => FaceTurns.shared.on
                  ? const FaceDot()
                  : const SizedBox.shrink(),
            ),
            if (widget.setlist case final l?)
              PagePill(
                lead: l10n.readerSetlistPosition(
                  _pieceSlot + 1,
                  l.scoreIds.length,
                ),
                label: _score.title,
                visible: _piecePill,
              ),
          ],
        ),
      ),
      if (_backTo case final back?)
        PositionedDirectional(
          start: 16,
          bottom: 16 + safe.bottom,
          child: AmberButton(
            icon: TablerIcons.arrow_back_up,
            label: l10n.readerBackToPage(back + 1),
            height: 40,
            radius: 20,
            onTap: () {
              _goTo(back);
              _update(() => _backTo = null);
            },
          ),
        ),
      if (_annotating)
        // Always Positioned: a bare zero-size child would shrink the
        // reader's Stack to nothing and blank the screen.
        Positioned(
          bottom: 16 + safe.bottom,
          left: 0,
          right: 0,
          child: ListenableBuilder(
            listenable: _annotation,
            builder: (context, _) => _annotation.linkStart == null
                ? const SizedBox.shrink()
                : Center(
                    child: PagerPill(
                      label: l10n.readerPagerLabel(_page + 1, count),
                      onStep: (d) => _view.currentState?.step(d),
                    ),
                  ),
          ),
        ),
      if (_editButtons)
        PositionedDirectional(
          end: 16,
          top: 16 + safe.top,
          // Stops above the keyboard while its label is being typed.
          bottom: 16 + safe.bottom + MediaQuery.viewInsetsOf(context).bottom,
          child: Align(
            alignment: AlignmentDirectional.topEnd,
            child: ListenableBuilder(
              listenable: _marks,
              builder: (context, _) => ButtonsEditorPanel(
                marks: _marks,
                page: _page,
                placing: _placing,
                selected: _selectedButton,
                onPlacing: (v) => _update(() => _placing = v),
                onSelect: (b) => _update(() => _selectedButton = b),
                onDone: () => _update(() {
                  _editButtons = false;
                  _placing = false;
                  _selectedButton = null;
                }),
              ),
            ),
          ),
        ),
      if (_crop case final c?)
        Positioned(
          left: 12,
          right: 12,
          bottom: 16 + safe.bottom,
          child: Center(
            child: CropBar(draft: c, onDone: () => _applyCrop(c, document)),
          ),
        ),
      if (_finding)
        Positioned(
          top: (_controls ? 62 : 16) + safe.top,
          left: 12,
          right: 12,
          child: Center(
            child: FindBar(
              search: (q) => findInScore(q, _marks, text: _text, ink: _ink),
              onHit: (h) {
                _goTo(h.page);
                _update(() => _hit = h);
              },
              onClose: () => _update(() {
                _finding = false;
                _hit = null;
              }),
            ),
          ),
        ),
      if (_toast != null)
        Positioned(
          top: 70 + safe.top,
          left: 0,
          right: 0,
          child: ReaderToast(message: _toast!),
        ),
    ];
  }

  List<Widget> _popovers(PdfDocument document, double safeTop) {
    void close() => _update(() => _pop = null);
    return readerPopoverLayer(
      pop: _pop!,
      top: 62 + safeTop,
      at: (
        score: _score,
        setlist: widget.setlist,
        setlistSlot: _pieceSlot,
        document: document,
        page: _page,
        marks: _marks,
        practice: _practice,
      ),
      does: (
        onDismiss: close,
        onPickPiece: (slot) {
          final i =
              _pieces?.entries.indexWhere((entry) => entry.slot == slot) ?? -1;
          _openPiece(i, direction: i > _pieceIndex ? 1 : -1);
        },
        onInfo: () => _update(() {
          _pop = null;
          _details = _score;
        }),
        onEditMetadata: (s) => _update(() {
          _pop = null;
          _details = s;
        }),
        onGoTo: _goTo,
        onTool: _onTool,
        onLocked: (t) =>
            _showToast(context.l10n.readerToolLocked(t.label(context.l10n))),
        onSettings: () => _update(() {
          _pop = null;
          _appSettings = true;
        }),
        onSupport: () => _update(() {
          _pop = null;
          _support = true;
        }),
        onEditSetlist: (l) {
          close();
          _editSetlist(l);
        },
        onShareSetlist: (l) => _update(() {
          _pop = null;
          _sharing = l;
          _toolCard = ToolCard.shareSetlist;
        }),
        onToast: _showToast,
      ),
    );
  }
}
