part of 'score_view.dart';

/// The two layouts of [ScoreView] (pages scrolling vertically, for
/// landscape single page or Continuous; one page or a two-page spread),
/// and swipes between pages.
const _spreadPadding = 24.0;
const _spreadGap = 20.0;

extension _Layouts on ScoreViewState {
  void _onSwipe(Offset delta) {
    if (!widget.enabled || !widget.prefs.swipe) return;
    if (delta.dx.abs() > 50 && delta.dx.abs() > delta.dy.abs()) {
      final dir = delta.dx < 0 ? 1 : -1;
      if (widget.scrollMode) {
        final target = (_scrollPage + dir).clamp(0, _pageCount - 1);
        widget.onPageChanged(target);
      } else {
        widget.onTurn(dir);
      }
    }
  }

  Widget _scrollView() {
    return LayoutBuilder(
      builder: (context, box) {
        _scrollLaidOut(box.biggest);
        return _scrollList();
      },
    );
  }

  Widget _scrollList() {
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0) return false;
        if ((n is ScrollStartNotification && n.dragDetails != null) ||
            (n is UserScrollNotification &&
                n.direction != ScrollDirection.idle)) {
          _clearScrollTarget();
        }
        if (n is! ScrollUpdateNotification) return false;
        final viewport = n.metrics.viewportDimension;
        final p = ((n.metrics.pixels + viewport / 3) / _pageHeight())
            .floor()
            .clamp(0, _pageCount - 1);
        if (p != _scrollPage) {
          _scrollPage = p;
          widget.onPageChanged(p);
        }
        return false;
      },
      child: GestureDetector(
        // Fling velocity (px/s) scaled into the same threshold as drag distance.
        onHorizontalDragEnd: (d) =>
            _onSwipe(Offset((d.primaryVelocity ?? 0) / 10, 0)),
        child: ColoredBox(
          color: EncoreColors.stage,
          child: ListView.separated(
            controller: _scroll,
            // Marking up: one finger draws instead of scrolling.
            physics: widget.enabled
                ? null
                : const NeverScrollableScrollPhysics(),
            // Start below the reader toolbar and end above the seek bar.
            padding: EdgeInsets.only(
              top: 56 + MediaQuery.paddingOf(context).top,
              bottom: 80,
            ),
            itemCount: _pageCount,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _scorePage(i),
          ),
        ),
      ),
    );
  }

  /// The spread starting at page [first]: one page, or two side by side.
  /// Half-way through a half-page turn, the halves of two pages.
  Widget _spread(int first) {
    final l = widget.layout;
    if (l.halfView && l.half && first + 1 < _pageCount) {
      return Align(
        alignment: GeneralSettings.shared.pageAlign.alignment,
        child: HalfSpread(
          top: _scorePage(first + 1),
          bottom: _scorePage(first),
          split: l.split(first),
        ),
      );
    }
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: GeneralSettings.shared.pageAlign.cross,
              spacing: _spreadGap,
              children: [
                for (final p in pages) Flexible(child: page(p, shadow: true)),
              ],
            ),
          )
        : _single(page(pages.first), layout.fit);
  }

  /// One page, placed by the fit and Settings › Page alignment. Stretch
  /// fills the screen whatever the page's shape.
  Widget _single(Widget page, FitMode fit) {
    if (fit != FitMode.stretch) {
      return Align(
        alignment: GeneralSettings.shared.pageAlign.alignment,
        child: page,
      );
    }
    return LayoutBuilder(
      builder: (context, box) => SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(
            width: box.maxWidth,
            height: box.maxWidth / ScorePage.aspectRatio,
            child: page,
          ),
        ),
      ),
    );
  }

  /// The zoom pans a zoomed page for two fingers or a mouse, any way. One
  /// finger swipes sideways or pans up and down ([_Drag], [_VerticalPan]),
  /// and while annotating it's the pen's ([_fingers]).
  bool get _panEnabled => _zoomed && !widget.performing && _fingers != 1;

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
          widget.page == _dragTurnPage
              ? _spread(widget.page)
              : _turnAnimation(_spread(widget.page)),
          _spread,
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
                minScale: _keepsZoom ? _minScale : 1,
                maxScale: 4,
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
                child: pages!,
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
  Widget _turnAnimation(Widget content) {
    final g = GeneralSettings.shared;
    final kind = g.reduceMotion ? PageTransition.off : g.transition;
    // Alternate turns change one side only: the other page stays still.
    if (kind == PageTransition.off || widget.layout.alternate) return content;
    final dir = widget.direction;
    return TweenAnimationBuilder<double>(
      key: ValueKey((widget.document, widget.page, widget.twoUp)),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: kind == PageTransition.curl ? 380 : 240),
      curve: const Cubic(0.2, 0.8, 0.2, 1),
      builder: (context, t, child) => switch (kind) {
        PageTransition.fade => Opacity(opacity: t, child: child),
        // A page swinging in from its spine, like turning a leaf.
        PageTransition.curl => Transform(
          alignment: dir >= 0 ? Alignment.centerLeft : Alignment.centerRight,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY((dir >= 0 ? -1 : 1) * (1 - t) * 1.2),
          child: Opacity(opacity: 0.4 + 0.6 * t, child: child),
        ),
        _ => Opacity(
          opacity: 0.35 + 0.65 * t,
          child: Transform.translate(
            offset: Offset(dir * 28 * (1 - t), 0),
            child: child,
          ),
        ),
      },
      child: content,
    );
  }
}
