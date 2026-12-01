part of 'reader_screen.dart';

/// The controls over the score in [ReaderScreen]: top bar, popovers, seek
/// bar, corner pills, toast, the Back pill after a jump, the face-gesture
/// dot, and the bars of the on-page editors (buttons, crop, link pager).
extension _Chrome on _ReaderScreenState {
  List<Widget> _chrome(PdfDocument document, int count) {
    final safe = MediaQuery.paddingOf(context);
    final listOpen = switch (_pop) {
      ReaderPop.scores || ReaderPop.setlists || ReaderPop.tools => true,
      _ => false,
    };
    final editing = _editButtons || _crop != null;
    final showSeek =
        !_annotating &&
        !editing &&
        !listOpen &&
        (_controls || _prefs.alwaysShowSeek);
    final label = _twoUp
        ? '${_page + 1}–${(_page + 2).clamp(1, count)}'
        : '${_page + 1}';
    return [
      SlideInControls(
        visible: _controls && !_annotating && !editing && !_opts.performing,
        from: const Offset(0, -1),
        top: 0,
        child: ReaderTopBar(
          score: _score,
          setlist: widget.setlist,
          openPop: _pop,
          onPop: _togglePop,
          onAnnotate: () => _onTool(ReaderTool.annotate),
          metronome: _practice.metronome,
          tools: _practice,
        ),
      ),
      if (_pop != null) ..._popovers(document, safe.top),
      SlideInControls(
        visible: showSeek && !_opts.performing,
        from: const Offset(0, 1),
        bottom: 16 + safe.bottom,
        horizontal: 12,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: switch (_setlistSeek(_page)) {
                  // Through the whole setlist. Spreads start afresh in
                  // each piece, so it seeks single pages.
                  final setlist? => SeekBar(
                    pages: setlist,
                    twoUp: false,
                    paper: _opts.paper,
                    onScrubbing: (on) => _scrubbing = on,
                  ),
                  null => SeekBar(
                    pages: SeekPages.score(
                      document: document,
                      page: _page,
                      onSeek: _goTo,
                      bookmarkAt: _marks.bookmarkAt,
                    ),
                    twoUp: _twoUp,
                    paper: _opts.paper,
                    onScrubbing: (on) => _scrubbing = on,
                  ),
                },
              ),
              const SizedBox(width: 8),
              AutoscrollButton(
                paged: _autoTurns,
                running: _opts.scrolling,
                open: _transport,
                onTap: () => _update(() => _transport = !_transport),
              ),
            ],
          ),
        ),
      ),
      // Built only while open, sized to itself in the corner.
      if (showSeek && _transport && !_opts.performing)
        Positioned(
          right: 12,
          bottom: 16 + safe.bottom + 56,
          child: AutoscrollTransport(
            paged: _autoTurns,
            running: _opts.scrolling,
            seconds: _autoTurns ? _opts.pageSeconds : _opts.scrollSeconds,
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
                _opts.performing = true;
                _transport = false;
              });
              _showToast('Page locked · hold two fingers to unlock');
            },
          ),
        ),
      Positioned(
        right: 16,
        // Above the seek bar when it stays on screen.
        bottom:
            16 +
            safe.bottom +
            (_prefs.alwaysShowSeek ? 60 : 0) +
            (showSeek && _transport ? 56 : 0),
        child: Row(
          spacing: 8,
          children: [
            ListenableBuilder(
              listenable: Presenter.shared,
              builder: (context, _) => Presenter.shared.display == null
                  ? const SizedBox.shrink()
                  : PresentingChip(name: Presenter.shared.display!.name),
            ),
            ListenableBuilder(
              listenable: FaceTurns.shared,
              builder: (context, _) => FaceTurns.shared.on
                  ? const FaceDot()
                  : const SizedBox.shrink(),
            ),
            TurnPills(
              piece: widget.setlist == null
                  ? null
                  : (
                      lead:
                          '${setlistIndex(widget.setlist!, widget.score) + 1}'
                          ' of ${widget.setlist!.scoreIds.length}',
                      title: _score.title,
                    ),
              page: _prefs.pagePill ? '$label / $count' : null,
              showPiece: _piecePill,
              showPage: _pill,
            ),
            if (_upNext(count) case final next?)
              PagePill(lead: 'Up next', label: next.title, visible: true),
          ],
        ),
      ),
      if (_backTo case final back?)
        Positioned(
          left: 16,
          bottom: 16 + safe.bottom,
          child: AmberButton(
            icon: TablerIcons.arrow_back_up,
            label: 'Back to p. ${back + 1}',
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
                      label: 'p. ${_page + 1} / $count',
                      onStep: (d) => _view.currentState?.step(d),
                    ),
                  ),
          ),
        ),
      if (_editButtons)
        Positioned(
          right: 16,
          top: 16 + safe.top,
          bottom: 16 + safe.bottom,
          child: Align(
            alignment: Alignment.topRight,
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
        document: document,
        page: _page,
        marks: _marks,
        practice: _practice,
      ),
      does: (
        onDismiss: close,
        onInfo: () => _update(() {
          _pop = null;
          _details = true;
        }),
        onGoTo: _goTo,
        onTool: _onTool,
        onLocked: (t) => _showToast('${t.label} is locked by Restrictions'),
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
