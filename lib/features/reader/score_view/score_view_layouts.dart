part of 'score_view.dart';

/// The two layouts of [ScoreView]: pages scrolling vertically (landscape
/// single page, or Continuous), and one page or a two-page spread.
extension _Layouts on ScoreViewState {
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

  Widget _pagedView() {
    final pages = [
      for (
        var p = widget.page;
        p < widget.page + (widget.twoUp ? 2 : 1) && p < _pageCount;
        p++
      )
        p,
    ];
    final content = widget.twoUp
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 20,
              children: [
                for (final p in pages)
                  Flexible(child: _scorePage(p, shadow: true)),
              ],
            ),
          )
        : Center(child: _scorePage(pages.first));
    return ColoredBox(
      color: widget.twoUp ? EncoreColors.stage : widget.paper.color,
      child: InteractiveViewer(
        transformationController: _zoom,
        maxScale: 4,
        scaleEnabled: !widget.performing,
        panEnabled: _zoomed,
        onInteractionStart: (_) => _drag = Offset.zero,
        onInteractionUpdate: (d) {
          if (d.pointerCount == 1 && !_zoomed) _drag += d.focalPointDelta;
          _refresh(); // panEnabled follows the zoom
        },
        onInteractionEnd: (_) {
          if (!_zoomed) _onSwipe(_drag);
          _drag = Offset.zero;
        },
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${widget.page}-${widget.twoUp}'),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 240),
          curve: const Cubic(0.2, 0.8, 0.2, 1),
          builder: (context, t, child) => Opacity(
            opacity: 0.35 + 0.65 * t,
            child: Transform.translate(
              offset: Offset(widget.direction * 28 * (1 - t), 0),
              child: child,
            ),
          ),
          child: content,
        ),
      ),
    );
  }
}
