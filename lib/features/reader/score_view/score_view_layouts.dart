part of 'score_view.dart';

/// The two layouts of [ScoreView] (pages scrolling vertically, for
/// landscape single page or Continuous; one page or a two-page spread),
/// and swipes between pages.
const _spreadPadding = 24.0;
const _spreadGap = 20.0;

extension _Layouts on ScoreViewState {
  void _onDesktopScrollSwipe(DragEndDetails details) {
    if (!widget.enabled || !widget.prefs.swipe) return;
    final speed = details.primaryVelocity ?? 0;
    if (speed.abs() > 500) _step(speed < 0 ? 1 : -1);
  }

  Widget _scrollView() {
    return LayoutBuilder(
      builder: (context, box) {
        _scrollLaidOut(box.biggest);
        return _scrollList();
      },
    );
  }

  /// The space over the scrolling list's first page, where offset 0 is:
  /// the room for the previous piece's page hung over it comes before.
  static const _scrollStart = ValueKey('scrollStart');

  Widget _scrollList() {
    final tail = _scrollTail;
    final head = _scrollHead;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0) return false;
        _scrollNotified(n);
        if ((n is ScrollStartNotification && n.dragDetails != null) ||
            (n is UserScrollNotification &&
                n.direction != ScrollDirection.idle)) {
          _clearScrollTarget();
        }
        if (n is! ScrollUpdateNotification) return false;
        final viewport = n.metrics.viewportDimension;
        final p = _pages.pageAt(n.metrics.pixels + viewport / 3);
        if (p != _scrollPage) {
          _scrollPage = p;
          widget.onPageChanged(p);
        }
        return false;
      },
      child: GestureDetector(
        // Touch flings are owned by the score's pointer listener.
        supportedDevices: const {
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
        },
        onHorizontalDragEnd: _onDesktopScrollSwipe,
        child: ColoredBox(
          color: EncoreColors.stage,
          child: CustomScrollView(
            controller: _scroll,
            // Offset 0 stays the first page's top, with the previous
            // piece's page laid out above it (below 0).
            center: _scrollStart,
            // Marking up: one finger draws instead of scrolling.
            physics: widget.enabled
                ? null
                : const NeverScrollableScrollPhysics(),
            slivers: [
              // In a setlist the previous piece's last page hangs over the
              // first ([_ScrollPieces]): drawn by the space under it, so
              // it shows whenever that does; this only makes room for it.
              if (head != null)
                SliverToBoxAdapter(child: SizedBox(height: _headExtent)),
              // Start below the reader toolbar.
              SliverToBoxAdapter(
                key: _scrollStart,
                child: SizedBox(
                  height: _scrollTopPad,
                  child: head == null ? null : _headPage(head),
                ),
              ),
              SliverVariedExtentList.builder(
                // In a setlist the next piece's first page hangs under the
                // last ([_ScrollPieces]).
                itemCount: _pageCount + (tail == null ? 0 : 1),
                // Each page's height is known ([_pages]): a jump far down a
                // long score lays out only the pages it lands on.
                itemExtentBuilder: (i, _) => tail != null && i == _pageCount
                    ? _tailExtent
                    : _scrollExtent(i),
                itemBuilder: (_, i) => tail != null && i == _pageCount
                    ? _tailPage(tail)
                    : Padding(
                        padding: EdgeInsets.only(
                          bottom: i < _pageCount - 1 ? _Scroll._pageGap : 0,
                        ),
                        child: _scorePage(i),
                      ),
              ),
              // End above the seek bar.
              SliverToBoxAdapter(child: SizedBox(height: _scrollBottomPad)),
            ],
          ),
        ),
      ),
    );
  }

  /// The spread starting at page [first]: one page, or two side by side.
  /// Half-way through a half-page turn, the halves of two pages: on the
  /// last page, the next piece's first page over it.
  Widget _spread(int first) {
    final l = widget.layout;
    final next = widget.nextPiece;
    final top = !l.halfView || !l.half
        ? null
        : first + 1 < _pageCount
        ? _scorePage(first + 1)
        : first == _pageCount - 1 && next != null
        ? _piecePage(next, 0)
        : null;
    if (top != null) {
      return Align(
        alignment: GeneralSettings.shared.pageAlign.alignment,
        child: HalfSpread(
          top: top,
          bottom: _scorePage(first),
          split: l.split(first),
        ),
      );
    }
    if (_bridgeSpread(first) case final bridge?) return bridge;
    return _spreadOf(
      first,
      _pageCount,
      _scorePage,
      twoUp: widget.twoUp,
      layout: l,
    );
  }

  /// The spread starting at page [first] of a score [count] pages long,
  /// each page built by [page].
  Widget _spreadOf(
    int first,
    int count,
    ScorePage Function(int index, {bool shadow}) page, {
    required bool twoUp,
    required ScoreLayout layout,
  }) {
    final pages = twoUp
        ? spreadPages(first, count, alternate: layout.alternate)
        : [first];
    return twoUp
        ? Padding(
            padding: const EdgeInsets.all(_spreadPadding),
            child: SpreadRow(
              pages: [for (final p in pages) page(p, shadow: true)],
              blankAt: spreadBlankAt(
                first,
                count,
                alternate: layout.alternate,
              ),
              gap: _spreadGap,
              alignment: GeneralSettings.shared.pageAlign.alignment,
            ),
          )
        : Align(
            alignment: GeneralSettings.shared.pageAlign.alignment,
            child: page(pages.first),
          );
  }

  /// The zoom pans a zoomed page for two fingers or a mouse, any way. One
  /// finger swipes sideways or pans up and down ([_Drag], [_VerticalPan]),
  /// and while annotating it's the pen's ([_fingers]).
  /// In annotate mode two fingers pan the page at any zoom
  /// ([ScoreView.canvasZoom]); placing links and buttons, a mouse drags
  /// it too (annotating, a mouse is the pen).
  bool get _panEnabled =>
      !widget.performing &&
      _fingers != 1 &&
      (_zoomed || (widget.canvasZoom && (_fingers > 1 || !widget.annotating)));

  /// The zoom was built letting the page pan or not, and that has since
  /// changed (a finger, or the zoom itself): build the zoom again.
  void _syncPan() {
    if (_panEnabled != _panShown) _panTick.value++;
  }

  Widget _pagedView() {
    return LayoutBuilder(
      builder: (context, box) {
        _laidOut(box.biggest);
        // Built once here; a change in whether the zoom may pan builds
        // only the zoom again ([_panTick]), never these pages.
        final pages = _swipeStrip(
          _turning(_spread(widget.page), current: true),
          (first) => _turning(_spread(first)),
        );
        return ColoredBox(
          color: EncoreColors.stage,
          child: ValueListenableBuilder<int>(
            valueListenable: _panTick,
            child: pages,
            builder: (context, _, pages) {
              _panShown = _panEnabled;
              return InteractiveViewer(
                transformationController: _zoom,
                minScale: _keepsZoom || widget.canvasZoom ? _minScale : 1,
                maxScale: 4,
                // A canvas pans freely, off past the page's edges.
                boundaryMargin: widget.canvasZoom
                    ? const EdgeInsets.all(double.infinity)
                    : EdgeInsets.zero,
                scaleEnabled: !widget.performing,
                panEnabled: _panShown,
                // A finger or mouse swipes through [_Drag]; only a
                // trackpad's swipe comes this way.
                onInteractionStart: (_) {
                  _zoomAtStart = _zoom.value.clone();
                  if (!_pointerGesture) _swipeStart();
                },
                onInteractionUpdate: (d) {
                  if (d.pointerCount > 1) {
                    _cancelSwipe();
                  } else if (!_zoomed && !_pointerGesture) {
                    _swipeUpdate(d.focalPointDelta);
                  }
                  _syncPan();
                },
                onInteractionEnd: (d) {
                  if (_zoomAtStart case final m? when !_near(m, _zoom.value)) {
                    _saveZoom();
                  }
                  if (!_pointerGesture) {
                    _swipeEnd(d.velocity.pixelsPerSecond.dx);
                  }
                },
                // The wheel scrolls and turns; Ctrl or Cmd with it zooms.
                child: Listener(onPointerSignal: _wheel, child: pages),
              );
            },
          ),
        );
      },
    );
  }
}

/// How a page turn animates (Settings › Page transitions; Reduce motion
/// turns it off).
extension _Transitions on ScoreViewState {
  PageTransition get _transition {
    final g = GeneralSettings.shared;
    return g.reduceMotion || Motion.reduced ? PageTransition.off : g.transition;
  }

  /// A new spread showing ([_turnShown]) turns in, unless a swipe already
  /// brought it ([_dragTurnPage]), transitions are off, or it's an
  /// alternate turn (one side changes only: the other page stays still).
  void _syncTurn() {
    final shown = (widget.document, widget.page, widget.twoUp);
    if (shown == _turnShown) return;
    _turnShown = shown;
    final kind = _transition;
    if (kind == PageTransition.off ||
        widget.layout.alternate ||
        widget.scrollMode ||
        widget.page == _dragTurnPage) {
      _turn.value = 1;
      return;
    }
    _turn.duration = Duration(
      milliseconds: kind == PageTransition.curl ? 380 : 240,
    );
    _turn.forward(from: 0);
  }

  /// [spread] as it turns in ([TurnMotion]); a [current] one follows the
  /// turn's animation, the others beside it are wrapped alike, still, so
  /// one keeps its pages as it becomes the current spread.
  Widget _turning(Widget spread, {bool current = false}) => TurnMotion(
    animation: current ? _turnCurve : kAlwaysCompleteAnimation,
    kind: _transition,
    direction: widget.direction,
    stage: EncoreColors.stage,
    child: spread,
  );
}
