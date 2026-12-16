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
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Directionality(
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
    );
  }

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

    return [
      _connectionNotice(safe),
      SlideInControls(
        visible:
            (_controls || _reflowPaused) &&
            !_annotating &&
            !editing &&
            !_session.performing,
        from: const Offset(0, -1),
        top: 0,
        // Keep the outgoing bar for its slide, then stop building its
        // buttons and title on each piece change until it is visible.
        builder: (_) => _opts.reflow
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
                above: _tabBar(),
              ),
      ),
      // Always there, so popovers opened once stay built between opens.
      Positioned.fill(
        key: const ValueKey('reader-popovers'),
        child: _popovers(document, safe.top),
      ),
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
            move: _autoTurns || _opts.reflow ? null : _opts.scrollMove,
            onMove: (m) {
              _opts.scrollMove = m;
              _changedDisplay();
            },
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
      if (_backTo case final back?)
        PositionedDirectional(
          start: 16,
          bottom: 16 + safe.bottom,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: AmberButton(
              icon: TablerIcons.arrow_back_up,
              label: switch (_backPiece) {
                // Back into the piece a button left.
                final piece? when piece != _pieceIndex =>
                  l10n.readerBackToScore(_pieces!.scores[piece].title),
                _ => l10n.readerBackToPage(back + 1),
              },
              height: 40,
              radius: 20,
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
            ),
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
                        inSetlist: widget.setlist != null,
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
      if (_crop case final c?)
        Positioned(
          left: 12,
          right: 12,
          bottom: 16 + safe.bottom,
          child: Center(
            child: CropBar(
              draft: c,
              pages: _cropPages(count),
              onSelectPage: _selectCropPage,
              onDone: () => _applyCrop(c, document),
            ),
          ),
        ),
      if (_finding)
        Positioned(
          top: (_controls ? 62 + _tabsHeight : 16) + safe.top,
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
          top: 70 + safe.top,
          left: 0,
          right: 0,
          child: ReaderToast(message: _toast!),
        ),
    ];
  }

  Widget _popovers(PdfDocument document, double safeTop) {
    // Like opening one, shutting it builds only the controls.
    void close() => _closePop();
    // The title dropdown shut after changing the running order. A card it
    // opened (Share, a score's details) is left to finish first, and so is
    // a screen in front: this builds again once the reader is back.
    if (_pop != ReaderPop.info &&
        _setlistEditedSlot != null &&
        _toolCard == null &&
        _details == null &&
        _inFront) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _readEditedSetlist());
    }
    return ReaderPopoverLayer(
      open: _pop,
      top: 62 + safeTop + _tabsHeight,
      at: (
        score: _score,
        setlist: widget.setlist,
        setlistSlot: _pieceSlot,
        document: document,
        page: _page,
        lastPage: _twoUp && !_opts.continuous && !_opts.reflow
            ? math.min(_page + 1, document.pages.length - 1)
            : _page,
        marks: _marks,
        practice: _practice,
      ),
      does: (
        onDismiss: close,
        onOpenPop: (pop) => _setChrome(() => _pop = pop),
        onPickPiece: (slot) {
          final i =
              _pieces?.entries.indexWhere((entry) => entry.slot == slot) ?? -1;
          _openPiece(i, direction: i > _pieceIndex ? 1 : -1);
        },
        onEditMetadata: (s) => _update(() {
          _pop = null;
          _details = s;
        }),
        onGoTo: _goTo,
        onShowPage: (page) => _goTo(page, keepPop: true),
        // The Tools menu and search: the tool goes first among search's
        // recents.
        onTool: (t) {
          RecentSearches.shared.used(RecentPick.tool(t));
          _onTool(t);
        },
        onLocked: (t) =>
            _showToast(context.l10n.readerToolLocked(t.label(context.l10n))),
        onSettings: () => _update(() {
          _pop = null;
          _appSettings = true;
        }),
        onSettingAt: (e) {
          _pop = null;
          _openSettingAt(e);
        },
        onSupport: () => _update(() {
          _pop = null;
          _support = true;
        }),
        onEditSetlist: (l) {
          close();
          _editSetlist(l);
        },
        onAddToSetlist: (l) {
          close();
          _editSetlist(l, adding: true);
        },
        onSetlistEdited: (slot) => _setlistEditedSlot = slot,
        onShareSetlist: (l) => _update(() {
          _pop = null;
          _sharing = l;
          _toolCard = ToolCard.shareSetlist;
        }),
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
    ReaderPop.info => widget.setlist != null,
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
  void _togglePop(ReaderPop pop) => _setChrome(() {
    _pop = _pop == pop ? null : pop;
    // The toolbar is in use: it stays.
    _popShowedControls = false;
  });
}
