part of 'reader_screen.dart';

/// The reader's page and everything over it, once the PDF is open.
extension _Body on _ReaderScreenState {
  Widget _readerScaffold() {
    // As the library has it now: an edit of its book's pages, or of its
    // bookmark, changes which pages a piece shows.
    _current = _score;
    return Scaffold(
      backgroundColor: EncoreColors.stage,
      // The keyboard goes over the music instead of squeezing it; panels
      // that take typing (search) size themselves to what it leaves.
      resizeToAvoidBottomInset: false,
      body: ScoreDocumentBuilder(
        score: _current,
        // Moving on through a setlist, the piece is already open: no
        // loading frame while its reference catches up.
        builder: (context, opened) {
          _wontOpen = false;
          return switch (opened ?? _pieces?.documentAt(_pieceIndex)) {
            final document? => _body(document),
            null => _pendingPage(),
          };
        },
        // A PDF that won't open says so, with ways out, instead of a
        // spinner that never ends.
        errorBuilder: (context, _, retry) {
          final document = _pieces?.documentAt(_pieceIndex);
          _wontOpen = document == null;
          if (document != null) return _body(document);
          return _noPages(
            context,
            (openLibrary) => PdfOpenFailedNotice(
              score: _current,
              onRetry: retry,
              onOpenLibrary: openLibrary,
            ),
          );
        },
        missingBuilder: _withoutPdf,
      ),
    );
  }

  /// Pieces recovered from the Trash show among the book's bookmarks again,
  /// with the title and pages those have now ([syncBookmarkItems]).
  void _adoptPieces() {
    if (WindowMode.scoreWindow || _score.isItem) return;
    if (Library.shared.isTrashed(_score.id)) return;
    final marks = _marks;
    if (strayPieces(_score, marks).isEmpty && !piecesBehind(marks)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => marks.changed());
  }

  /// The open popover has a text field (a list with its search, Search, or Notes):
  /// keys that type or move the caret go to it, not to the reader.
  bool get _popTypes => switch (_pop) {
    ReaderPop.scores || ReaderPop.setlists || ReaderPop.search => true,
    // In a setlist the title dropdown is a list popover too.
    ReaderPop.info => _setlist != null,
    ReaderPop.practice => _practice.selected == PracticeTool.notes,
    _ => false,
  };

  Widget _body(PdfDocument document) {
    final count = document.pages.length;
    final revision = _pieceRevision;
    // Turned back into this piece from the next: open on its last page.
    if (_page < 0) _page = _lastSpread(count);
    // After a page edit the score may be shorter.
    if (_page >= count) _page = (count - 1).clamp(0, count);
    // Turned on its side, a spread may show one page fewer.
    if (_crop case final c? when !_cropPages(count).contains(c.page)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_crop, c)) _update(_cropFollows);
      });
    }
    _publishPage();
    if (!identical(_shownDocument, document)) {
      if (_shownDocument != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _dropCopied());
      }
      _shownDocument = document;
      unawaited(_openedDocument(document));
      _adoptPieces();
    }
    if (_finding) _indexScores(document);
    // Reflow: find the systems on pages that have none yet, this one
    // first.
    if (_opts.reflow && !identical(_zonesFor, document)) {
      _zonesFor = document;
      unawaited(_marks.detectZones(document, from: _page));
    }
    final safe = MediaQuery.paddingOf(context);
    final editing = _editor != null || _crop != null;
    // Opening a popover builds only the controls ([_togglePop]): the keys,
    // which a list popover shares with its search field, listen for that
    // too.
    return ListenableBuilder(
      listenable: Listenable.merge([
        _chromeTick,
        _annotation,
        _practice.selection,
        ?_editor,
      ]),
      builder: (context, child) => ReaderKeys(
        bindings: {
          // Undo, redo and Delete for the ink, unless a field is open.
          // First, so they win over a page-turn key bound to the same.
          if (_annotating && !editing && !_cardOpen && !_finding && !_popTypes)
            ...annotationShortcuts(_annotation),
          ...readerShortcuts(
            onAction: _onAction,
            pageTurns: !_cardOpen,
            closes: _cardAction,
            // Keys that type stay with the note, the popover's field or the
            // fields on a button's card; pedals and Page Up / Down still
            // turn.
            typing:
                _annotation.textEdit != null ||
                _popTypes ||
                _finding ||
                (_editor?.hasSelection ?? false),
            onFind: () => _update(() => _finding = true),
            onEscape: _escape,
          ),
        },
        child: child!,
      ),
      child: Focus(
        autofocus: true,
        // The piano docks under the score, which shrinks to make room.
        child: LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              Expanded(
                // The crop controls sit beside or under the page, which
                // shrinks to make room, so they never cover a corner.
                child: CropLayout(
                  aspects: _crop == null
                      ? null
                      : [
                          for (final p in _cropPages(count))
                            pageAspect(document, p),
                        ],
                  controls: (context, shape) => CropBar(
                    draft: _crop!,
                    shape: shape,
                    pages: _cropPages(count),
                    onSelectPage: _selectCropPage,
                    onDone: () => _applyCrop(_crop!, document),
                    onCancel: _cancelCrop,
                  ),
                  child: _pageStack(document, count, revision, safe, editing),
                ),
              ),
              PianoDock(
                piano: PianoController.shared,
                maxHeight: box.maxHeight * 0.6,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Page 3 of 12", or "Pages 3–4 of 12" two-up, for screen readers.
  String _pageLabel(int count) {
    final l10n = context.l10n;
    final last = _twoUp ? math.min(_page + 2, count) : _page + 1;
    final label = last > _page + 1
        ? l10n.readerPagesShown(_page + 1, last, count)
        : l10n.readerPageShown(_page + 1, count);
    // In a setlist the last page can share its spread with the next
    // piece's first: that page is named too.
    if (!_twoUp || _page != count - 1 || !_bridgesOn(_pieceIndex)) {
      return label;
    }
    final next = _pieces!;
    final i = _adjacent(_pieceIndex, 1);
    final shown = l10n.readerPageShown(1, next.pagesIn(i));
    return '$label; ${next.scores[i].title}, $shown';
  }

  Widget _pageStack(
    PdfDocument document,
    int count,
    int revision,
    EdgeInsets safe,
    bool editing,
  ) => BackdropGroup(
    // The frosted bars and popovers over the page share one backdrop
    // instead of each reading the screen again (BackdropFilter.grouped).
    child: _pageLayers(document, count, revision, safe, editing),
  );

  Widget _pageLayers(
    PdfDocument document,
    int count,
    int revision,
    EdgeInsets safe,
    bool editing,
  ) => Stack(
    // Fill the body whatever the children are: the Scaffold gives
    // loose constraints, so one zero-size non-positioned child
    // would otherwise collapse the whole reader.
    fit: StackFit.expand,
    children: [
      Positioned.fill(
        // A turn with nothing else on screen showing the page rebuilds
        // only this ([_showTurn]). Its own layer: the controls and
        // popovers over it change without painting the page again.
        child: RepaintBoundary(
          // Lifted while a note is typed, so the keyboard doesn't cover it.
          child: ValueListenableBuilder<double>(
            valueListenable: _annotation.keyboardLift,
            builder: (context, lift, child) =>
                Transform.translate(offset: Offset(0, -lift), child: child),
            child: ListenableBuilder(
              listenable: _turnTick,
              // Screen readers hear which page shows ("Page 3 of 12").
              builder: (context, _) => Semantics(
                container: true,
                label: _pageLabel(count),
                child: ScoreView(
                  key: _view,
                  document: document,
                  pieceRevision: revision,
                  page: _page,
                  direction: _direction,
                  jumped: _jumped,
                  twoUp: _twoUp,
                  scrollMode: _scrollMode,
                  layout: _layout(_marks),
                  // Cropping starts at the whole page, and a zoom made
                  // then isn't kept.
                  pageZoom: _cropping ? null : (p) => _zoomsHere[p],
                  onZoomed: _cropping ? null : _pageZoomed,
                  paper: _opts.paper,
                  prefs: _prefs,
                  enabled: !_annotating && !_display && !_cardOpen && !editing,
                  annotating:
                      _annotating && !_display && !_cardOpen && !editing,
                  // Marking up or placing links and buttons: the page is a
                  // canvas, zoomed out past the fit and panned with two fingers.
                  canvasZoom: _annotating || _editor != null,
                  performing: _session.performing,
                  controlsHidden: () => !_controls,
                  pageOverlay: (i) => _pageOverlay(i, document),
                  onTurn: (dir) {
                    if (revision == _pieceRevision) _turn(dir, count);
                  },
                  onPastEnd: (dir) {
                    if (revision == _pieceRevision) _turnPastEnd(dir);
                  },
                  renderNeighbours: _pieceIndex < 0 ? null : _renderNeighbours,
                  alternateOffset: _alternateOffset,
                  leadsSpread: Ensemble.shared.leadsSpread,
                  slidePiece:
                      _pieceIndex >= 0 &&
                          (_twoUp || Ensemble.shared.leadsSpread) &&
                          !_scrollMode
                      ? _slidePiece
                      : null,
                  canCross: _pieceIndex < 0
                      ? null
                      : (dir) => _destination(dir) != null,
                  previousPiece: _neighbour(-1, count),
                  nextPiece: _neighbour(1, count),
                  onSwipedPast: (dir) {
                    if (revision == _pieceRevision) {
                      _turnPastEnd(dir, swiped: true);
                    }
                  },
                  scrollRun: _cropping ? null : _scrollRun(revision),
                  still: _still,
                  fromEnd: _fromEnd,
                  onPageChanged: (p) {
                    if (revision != _pieceRevision) return;
                    final full = _turnShowsElsewhere;
                    final onward = p > _page;
                    _page = p;
                    _buttonCursor = -1;
                    // Moving on teaches the audio, as a turn does. Not the
                    // way to where a cue or a jump goes, nor a little way
                    // back over the page's edge.
                    if (onward && (_view.currentState?.movesOn ?? false)) {
                      _practice.addCue(p + 1);
                    }
                    _showTurn(full);
                  },
                  onStepped: _steppedByHand,
                  onToggleControls: () {
                    // Shuts an open popover first; like opening it, that builds
                    // only the controls and the keys ([_togglePop]).
                    if (_pop != null) return _closePop();
                    if (_tapWhileScrolling()) return;
                    _setChrome(() {
                      if (_transport) {
                        _transport = false;
                      } else {
                        _controls = !_controls;
                      }
                    });
                  },
                  onAnnotate: _startAnnotating,
                  onStylusMarkup: () => _byStylus = _annotating,
                  // The page being cropped shows whole, under the handles;
                  // the other page of a spread at the box it has so far.
                  geometryRevision: (
                    _measurementRevision,
                    _marks,
                    _marks.revision,
                    _crop?.page,
                  ),
                  pageCrop: _shownCrop,
                  linesOf: (p) => _lines.of(document, p),
                  onCorner: _onCorner,
                  onGesture: _onGesture,
                  reflow: _opts.reflow && !_cropping
                      ? _reflowZones(document, count)
                      : null,
                  reflowFinding: _opts.reflow && _reflowMore(document, count),
                  reflowZoom: _opts.reflowZoom,
                  onReflowZoom: _reflowZoomed,
                  onLockedTaps: () => _showToast(context.l10n.readerUnlockHint),
                  onUnlock: _leavePerformance,
                ),
              ),
            ),
          ),
        ),
      ),
      if (_pendingTurn != null)
        Positioned.fill(
          child: GestureDetector(
            onHorizontalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0).abs() > 300) {
                _waitingTurns.add(d.primaryVelocity! < 0 ? 1 : -1);
              }
            },
            child: ColoredBox(color: EncoreColors.stage, child: _pendingPage()),
          ),
        ),
      Positioned.fill(child: VisiblePulse(metronome: _practice.metronome)),
      if (_annotating) ...[
        const Positioned.fill(child: AnnotationFrame()),
        // The ruler, over the page and under the toolbar.
        Positioned.fill(
          child: ListenableBuilder(
            listenable: _annotation,
            builder: (context, _) => _annotation.ruler
                ? RulerLayer(ruler: _annotation.rulerGuide)
                : const SizedBox.shrink(),
          ),
        ),
        Positioned.fill(
          child: AnnotationToolbarLayer(
            page: _page + 1,
            session: _annotation,
            topInset: 8 + safe.top,
            back: _backPill(),
            onDone: _stopAnnotating,
          ),
        ),
        // New stamp: the stamp maker, over everything while it's open.
        Positioned.fill(child: StampStudioLayer(session: _annotation)),
      ],
      // Showing or hiding the controls builds only them ([_chromeTick]).
      // The inner stack lets taps through wherever no control is.
      Positioned.fill(
        child: ListenableBuilder(
          listenable: _chromeTick,
          builder: (context, _) =>
              Stack(fit: StackFit.expand, children: _chrome(document, count)),
        ),
      ),
      if (_display) _displayCard(),
      ..._cards(count),
    ],
  );
}
