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
        return _scrollList(box.maxHeight);
      },
    );
  }

  /// The scrolling list, [height] tall: in a setlist, every piece near
  /// this one, one under another ([_Run]).
  Widget _scrollList(double height) {
    final run = _run;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0) return false;
        if ((n is ScrollStartNotification && n.dragDetails != null) ||
            (n is UserScrollNotification &&
                n.direction != ScrollDirection.idle)) {
          _clearScrollTarget();
        }
        _scrollNotified(n);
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
            // Offset 0 is the anchor piece's first page's top, just under
            // the top bar; the pieces before it are laid out above.
            center: _Run._pieceKey(run.anchor),
            anchor: height > 0 ? (_scrollTopPad / height).clamp(0.0, 1.0) : 0,
            // Marking up: one finger draws instead of scrolling.
            physics: widget.enabled
                ? null
                : const NeverScrollableScrollPhysics(),
            slivers: _runSlivers(),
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
        ? spreadPages(
            first,
            count,
            alternate: layout.alternate,
            offset: widget.alternateOffset,
          )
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
                offset: widget.alternateOffset,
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
                // A narrow page made as wide as the screen starts past 4.
                maxScale: math.max(4, _fitScale(_aspectAt(widget.page)) * 2),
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
                  // A trackpad counts as two pointers however it moves:
                  // its pinch tells by the scale (or a twist).
                  final pinch = _pointerGesture
                      ? d.pointerCount > 1
                      : (d.scale - 1).abs() > 0.02 || d.rotation.abs() > 0.05;
                  if (pinch) {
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

  /// The pages showing half-way through a half-page turn, as [_spread]
  /// puts them together: this one, and the next (after the last, the next
  /// piece's first). Empty otherwise.
  Set<(PdfDocument, int)> get _halves {
    final l = widget.layout;
    if (!l.halfView || !l.half) return const {};
    final next = widget.nextPiece;
    return {
      (widget.document, widget.page),
      if (widget.page + 1 < _pageCount)
        (widget.document, widget.page + 1)
      else if (next != null)
        (next.document, 0),
    };
  }

  /// A new spread showing ([_turnShown]) turns in, unless a swipe already
  /// brought it ([_dragTurnPage]), transitions are off, or it's an
  /// alternate turn (one side changes only: the other page stays still).
  /// Nor does a half-page turn to or from its half-way point: half the
  /// screen stays as it is, and turning it in again would flash the music
  /// being read.
  void _syncTurn() {
    final halvesBefore = _halvesShown;
    final halves = _halvesShown = _halves;
    final before = _turnShown;
    final shown = (widget.document, widget.page, widget.twoUp);
    if (shown == before) return;
    _turnShown = shown;
    final keepsHalf =
        halvesBefore.contains((shown.$1, shown.$2)) ||
        before != null && halves.contains((before.$1, before.$2));
    final kind = _transition;
    if (kind == PageTransition.off ||
        keepsHalf ||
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
