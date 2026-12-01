part of 'score_view.dart';

/// The two layouts of [ScoreView] (pages scrolling vertically, for
/// landscape single page or Continuous; one page or a two-page spread),
/// and swipes between pages.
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
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) {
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
        alignment: _pageAlign,
        child: HalfSpread(
          top: _scorePage(first + 1),
          bottom: _scorePage(first),
          split: l.split(first),
        ),
      );
    }
    return _spreadOf(first, _pageCount, _scorePage);
  }

  /// Where a page shorter than the screen sits (Settings › Page alignment).
  Alignment get _pageAlign => Alignment(0, GeneralSettings.shared.align.y);

  /// The spread starting at page [first] of a score [count] pages long,
  /// each page built by [page].
  Widget _spreadOf(
    int first,
    int count,
    ScorePage Function(int index, {bool shadow}) page,
  ) {
    final pages = widget.twoUp
        ? spreadPages(first, count, alternate: widget.layout.alternate)
        : [first];
    return widget.twoUp
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 20,
              children: [
                for (final p in pages) Flexible(child: page(p, shadow: true)),
              ],
            ),
          )
        : _single(page(pages.first));
  }

  /// One page, placed by the fit and alignment. Stretch fills the screen
  /// whatever the page's shape.
  Widget _single(Widget page) {
    if (widget.layout.fit != FitMode.stretch) {
      return Align(alignment: _pageAlign, child: page);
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

  Widget _pagedView() {
    return LayoutBuilder(
      builder: (context, box) {
        _laidOut(box.biggest);
        return ColoredBox(
          color: widget.twoUp ? EncoreColors.stage : widget.paper.color,
          child: InteractiveViewer(
            transformationController: _zoom,
            minScale: _keepsZoom ? _minScale : 1,
            maxScale: 4,
            scaleEnabled: !widget.performing,
            panEnabled: _zoomed && !widget.performing,
            onInteractionStart: (_) {
              _zoomAtStart = _zoom.value.clone();
              _swipeStart();
            },
            onInteractionUpdate: (d) {
              if (d.pointerCount == 1 && !_zoomed) {
                _swipeUpdate(d.focalPointDelta);
              }
              _refresh(); // panEnabled follows the zoom
            },
            onInteractionEnd: (d) {
              if (_zoomAtStart case final m? when !_near(m, _zoom.value)) {
                _saveZoom();
              }
              _swipeEnd(d.velocity.pixelsPerSecond.dx);
            },
            child: _swipeStrip(
              widget.page == _dragTurnPage
                  ? _spread(widget.page)
                  : _turnAnimation(_spread(widget.page)),
              _spread,
            ),
          ),
        );
      },
    );
  }
}

/// Reflow systems: each region enlarged to the screen width, in one
/// scrolling strip. The page shown is the one whose system is near the
/// top third of the screen.
extension _Reflow on ScoreViewState {
  Widget _reflowView(List<({int page, Rect rect})> zones) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth - 24;
        Size pageSize(Rect r) {
          final pw = w / r.width;
          return Size(pw, pw / ScorePage.aspectRatio);
        }

        final heights = [
          for (final z in zones) z.rect.height * pageSize(z.rect).height + 10,
        ];
        return NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            var y = n.metrics.pixels + n.metrics.viewportDimension / 3;
            var i = 0;
            while (i < heights.length - 1 && y > heights[i]) {
              y -= heights[i++];
            }
            final p = zones[i].page;
            if (p != _scrollPage) {
              _scrollPage = p;
              widget.onPageChanged(p);
            }
            return false;
          },
          child: ColoredBox(
            color: widget.paper.color,
            child: ListView.builder(
              controller: _scroll,
              physics: widget.enabled
                  ? null
                  : const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                12,
                56 + MediaQuery.paddingOf(context).top,
                12,
                80,
              ),
              itemCount: zones.length,
              itemBuilder: (_, i) {
                final z = zones[i];
                final size = pageSize(z.rect);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(
                    height: z.rect.height * size.height,
                    child: MusicClip(
                      document: widget.document,
                      page: z.page,
                      rect: z.rect,
                      pageSize: size,
                      paper: widget.paper.color,
                      outlined: false,
                    ),
                  ),
                );
              },
            ),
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
      key: ValueKey('${widget.page}-${widget.twoUp}'),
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
