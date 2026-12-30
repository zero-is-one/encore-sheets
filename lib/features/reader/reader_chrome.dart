part of 'reader_screen.dart';

/// The controls over the score in [ReaderScreen]: top bar, popovers, seek
/// bar, corner pills, toast, the Back pill after a jump, and the on-page
/// editors' panels and bars (Buttons, crop).
extension _Chrome on _ReaderScreenState {
  Widget _seekControls(PdfDocument document) {
    final setlistSeek = _setlistSeek(_page);
    final seek =
        setlistSeek ??
        SeekPages.score(
          document: document,
          scoreId: _ink.id,
          page: _page,
          onSeek: _goTo,
          bookmarkAt: _marks.bookmarkAt,
        );
    return SeekControlsRow(
      back: _backPill(),
      seek: Directionality(
        textDirection: TextDirection.ltr,
        child: SeekBar(
          pages: seek,
          twoUp: _twoUp,
          snapSpreads: setlistSeek == null,
          paper: _opts.paper,
          magnifier: _prefs.seekMagnifier,
          onScrubbing: (on) => _scrubbing = on,
          onGrid: () => _update(() => _grid = seek),
        ),
      ),
      play: AutoscrollButton(
        paged: _autoTurns,
        running: _session.scrolling,
        open: _transport,
        onTap: () => _update(() => _transport = !_transport),
      ),
    );
  }

  /// The Back pill after a jump ([_showBack]), else null.
  Widget? _backPill() {
    final back = _backTo;
    if (back == null) return null;
    final l10n = context.l10n;
    final piece = _backPiece;
    // Back into the piece a button left.
    final title = piece != null && piece != _pieceIndex
        ? _pieces!.scores[piece].title
        : null;
    return BackPill(
      label: title ?? l10n.bookmarkPage(back + 1),
      tooltip: title == null
          ? l10n.readerBackToPage(back + 1)
          : l10n.readerBackToScore(title),
      onTap: () {
        final piece = _backPiece;
        _update(() {
          _backTo = null;
          _backPiece = null;
        });
        if (piece != null && piece != _pieceIndex) {
          return _openPiece(
            piece,
            page: back,
            direction: piece > _pieceIndex ? 1 : -1,
          );
        }
        _goTo(back);
      },
    );
  }

  /// The second page of the open spread, else the open page.
  int _lastPageShown(PdfDocument? document) =>
      document != null && _twoUp && !_opts.continuous && !_opts.reflow
      ? math.min(_page + 1, document.pages.length - 1)
      : _page;

  List<Widget> _chrome(PdfDocument document, int count) {
    final safe = MediaQuery.paddingOf(context);
    final listOpen = _listOpen;
    final editing = _editor != null || _crop != null;
    final showSeek =
        !_annotating &&
        !editing &&
        !listOpen &&
        (_controls || _prefs.alwaysShowSeek);
    final l10n = context.l10n;

    // Along the bottom of the page. An open popover may reach down over
    // them, never they over it.
    final under = [
      SlideInControls(
        key: const ValueKey('reader-seek-controls'),
        visible: showSeek && !_session.performing,
        from: const Offset(0, 1),
        bottom: 16 + safe.bottom,
        horizontal: 12,
        builder: (_) => _seekControls(document),
      ),
      // Built only while open, sized to itself in the corner.
      if (showSeek && _transport && !_session.performing)
        PositionedDirectional(
          end: 12,
          bottom: 16 + safe.bottom + 56,
          // It scrolls rather than go over the top bar; with the piano
          // open on a phone held sideways, nothing is left below that.
          top:
              safe.top +
              (PianoController.shared.open && PhoneScreen.sideways(context)
                  ? 8
                  : _underBar),
          child: Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: AutoscrollTransport(
              paged: _autoTurns,
              running: _session.scrolling,
              seconds: _autoTurns ? _opts.pageSeconds : _screenSeconds,
              countdown: _turnCountdown,
              next: _opts.scrollNext,
              onPlay: _toggleScroll,
              onSlower: () => _scrollSpeed(1),
              onFaster: () => _scrollSpeed(-1),
              onAddTime: _addTime,
              move: _autoTurns ? null : _opts.scrollMove,
              onMove: (m) {
                _opts.scrollMove = m;
                _changedDisplay();
              },
              onNext: _setlist == null
                  ? null
                  : () {
                      // The pages stay as they are.
                      _update(() => _opts.scrollNext = !_opts.scrollNext);
                      _saveDisplay();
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
            if (_setlist?.placeOf(_pieceSlot) case final at?)
              PagePill(
                lead: l10n.readerSetlistPosition(at.number, at.of),
                label: _score.title,
                visible: _piecePill,
              ),
          ],
        ),
      ),
      if (!_session.performing && !_annotating && !editing && !listOpen)
        _sharedNotices(safe, aboveSeek: showSeek),
      if (_backupSpeaks && showSeek)
        Positioned(
          left: 12,
          right: 12,
          bottom: 16 + safe.bottom + 60,
          child: Center(
            child: BackupNotice(
              onSetUp: () => _update(() => _toolCard = ToolCard.backup),
            ),
          ),
        ),
      // With the seek bar, it's beside it ([_seekControls]); marking up,
      // the rail's layer keeps it clear of the rail.
      if (!_annotating && (!showSeek || _session.performing))
        if (_backPill() case final back?)
          PositionedDirectional(
            start: 12,
            bottom: 16 + safe.bottom,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: back,
            ),
          ),
    ];

    return [
      _connectionNotice(safe),
      if (!_annotating && !editing)
        Positioned.fill(
          key: const ValueKey('pinned-tools'),
          child: _pinnedTools(document, safe, aboveSeek: showSeek),
        ),
      SlideInControls(
        visible: _controls && !_annotating && !editing && !_session.performing,
        from: const Offset(0, -1),
        top: 0,
        // Keep the outgoing bar for its slide, then stop building its
        // buttons and title on each piece change until it is visible.
        builder: (_) => _opts.reflow
            ? _reflowBar()
            : ReaderTopBar(
                score: _score,
                setlist: _setlist,
                setlistSlot: _pieceSlot,
                openPop: _pop,
                onPop: _pickPop,
                onAnnotate: () => _onTool(ReaderTool.annotate),
                metronome: _practice.metronome,
                tools: _practice,
                above: _tabBar(),
              ),
      ),
      // Always there, so popovers opened once stay built between opens.
      Positioned.fill(
        key: const ValueKey('reader-popovers'),
        child: PopoversOverPiano(
          open: _pop != null,
          list: listOpen,
          under: under,
          builder: (under) => _popovers(document, safe.top, under: under),
        ),
      ),
      // The Buttons editor: its bar, and the menu or card beside a tap.
      // While a tap places a jump's landing they fold into the placing bar
      // at the top, out of the page's way, and come back once it's placed.
      if (_editor case final e?)
        Positioned.fill(
          // Where each finger or click lands, on the page or the bar, so a
          // menu or card opens beside it. It takes nothing from what's
          // under it.
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (d) => e.pointer = d.position,
            child: ListenableBuilder(
              listenable: e,
              builder: (context, _) => Stack(
                children: [
                  if (e.placing == Placing.nothing)
                    Positioned.fill(
                      child: ButtonsEditorLayer(
                        editor: e,
                        page: _page,
                        run: _linkRun,
                        inSetlist: _setlist != null,
                        onGoTo: _goTo,
                        onDone: () => _update(_closeEditor),
                        onPick: _placeAtSpot,
                        onChange: _changeMark,
                        onApplySize: _applyLinkSize,
                      ),
                    )
                  else ...[
                    if (_sideBySide(e))
                      Positioned.fill(child: _landingPicker(e, document, safe)),
                    Positioned(
                      top: 16 + safe.top,
                      left: 12 + safe.left,
                      right: 12 + safe.right,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: PlacingBar(
                            editor: e,
                            page: _page,
                            pageCount: count,
                            onStep: (d) => _view.currentState?.step(d),
                            // At the page's own shape, so its markings line
                            // up with it.
                            thumb: (context, i) => Center(
                              child: AspectRatio(
                                aspectRatio: pageAspect(document, i),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    PdfPageView(
                                      document: document,
                                      pageNumber: i + 1,
                                    ),
                                    PageMarkings(
                                      scoreId: _ink.id,
                                      document: document,
                                      page: i,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Side by side the right-hand page follows the
                            // strip; otherwise the reader turns to it.
                            onPickPage: _sideBySide(e) ? null : _goTo,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      if (_finding)
        Positioned(
          top: (_controls ? _underBar : 16) + safe.top,
          left: 12,
          right: 12,
          child: Center(
            child: FindBar(
              search: _findMatches,
              entire: _pieceIndex < 0 ? null : _entire,
              revision: (_indices.length, _pieceIndex, _marks.revision),
              initialQuery: _query,
              onQuery: (q) {
                _query = q;
                if (_hit != null) _update(() => _hit = null);
              },
              onScope: (all) => _update(() {
                _entire = all;
                _hit = null;
              }),
              onHit: _showMatch,
              onClose: () => _update(_closeFind),
            ),
          ),
        ),
      ?_noteCard(),
      if (_toast != null && _edgeToast)
        Positioned.fill(child: ReaderToast(message: _toast!, large: true))
      else if (_toast != null)
        Positioned(
          top: _barHeight + 14 + safe.top,
          left: 0,
          right: 0,
          child: ReaderToast(message: _toast!),
        ),
    ];
  }

  Widget _popovers(
    PdfDocument? document,
    double safeTop, {
    List<Widget> under = const [],
  }) {
    // Like opening one, shutting it builds only the controls.
    void close() => _closePop();
    // Whatever holds it up builds this again as it goes.
    if (_editedOrder() != null && _mayReadOrder) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _readEditedSetlist());
    }
    return ReaderPopoverLayer(
      open: _pop,
      // Without a PDF there's no reflow bar, whatever the view.
      top: document == null
          ? ReaderTopBar.heightIn(context) + 6 + _tabsHeight + safeTop
          : _underBar + safeTop,
      under: under,
      at: (
        score: _score,
        setlist: _setlist,
        setlistSlot: _pieceSlot,
        document: document,
        page: _page,
        lastPage: _lastPageShown(document),
        marks: _marks,
        practice: _practice,
      ),
      does: (
        onDismiss: close,
        onPickPiece: _pickPiece,
        onGoToPiece: (slot) {
          _pickPiece(slot, controls: _controls);
          if (!mounted || _pieceSlot != slot) return;
          // The popover stays open, on the notes of the piece it went to.
          _practice.select(PracticeTool.notes);
          _setChrome(() => _pop = ReaderPop.practice);
        },
        onEditMetadata: (s) => _update(() {
          _pop = null;
          _details = s;
        }),
        onGoTo: _goTo,
        onShowPage: (page) => _goTo(page, keepPop: true),
        onTool: _onTool,
        onSettings: () => _update(() {
          _pop = null;
          _appSettings = true;
        }),
        onSettingAt: (e) {
          _pop = null;
          _openSettingAt(e);
        },
        onEditSetlist: (l) {
          close();
          _editSetlist(l);
        },
        onAddToSetlist: (l) {
          close();
          _editSetlist(l, adding: true);
        },
        onSetlistEdited: (slot) => _setlistEditedSlot = slot,
        onOpenImported: _openMade,
        onShareSetlist: _shareSetlist,
        onToast: _showToast,
        onNewTab: (s) {
          close();
          _newTabFromStart(s);
        },
        // A Scores row's menu › New window, where this platform has score
        // windows. A score whose PDF is missing can't open in one.
        onNewWindow: WindowMode.scoreWindow || !ScoreWindows.shared.supported
            ? null
            : (s, page) {
                if (!ScoreWindows.shared.canOpen(s)) {
                  _showToast(context.l10n.scoreWindowFailed);
                  return;
                }
                close();
                unawaited(_openInWindow(s, page: page));
              },
        onNewSetlistTab: (l) {
          close();
          _newSetlistTab(l);
        },
        // A Setlists row's menu › Open in window: a score window on
        // the setlist's first score, reading from the setlist.
        onNewSetlistWindow:
            WindowMode.scoreWindow || !ScoreWindows.shared.supported
            ? null
            : (l) {
                close();
                unawaited(
                  ScoreWindows.shared.openSetlist(l).then((opened) {
                    if (!opened && mounted) {
                      _showToast(context.l10n.scoreWindowFailed);
                    }
                  }),
                );
              },
      ),
    );
  }

  /// A list popover is open: the seek bar makes way for it. (The keys
  /// turn pages all the same: see `_popTypes`.)
  bool get _listOpen => switch (_pop) {
    ReaderPop.scores ||
    ReaderPop.setlists ||
    ReaderPop.search ||
    ReaderPop.tools => true,
    // In a setlist the title dropdown is a list popover too.
    ReaderPop.info => _setlist != null,
    _ => false,
  };

  /// Backup may put its card over the page ([BackupNotice]): the controls
  /// show, and nothing else is open or being done.
  bool get _backupSpeaks =>
      _controls &&
      !WindowMode.scoreWindow &&
      !_session.performing &&
      !_session.scrolling &&
      !_display &&
      !_cardOpen &&
      !_finding &&
      !_transport &&
      !_opts.reflow &&
      _note == null &&
      _pop == null;

  /// Opens [pop] or shuts it. Only the controls build again (the keys
  /// listen too): nothing else on screen depends on which popover is
  /// open, and a turn checks [_turnShowsElsewhere] as it happens.
  void _togglePop(ReaderPop pop) {
    if (_askFirst(() => _togglePop(pop))) return;
    _setChrome(() {
      _pop = _pop == pop ? null : pop;
      // The toolbar is in use: it stays.
      _popShowedControls = false;
    });
  }
}
