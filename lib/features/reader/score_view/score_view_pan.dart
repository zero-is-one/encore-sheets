part of 'score_view.dart';

/// One finger up or down on a zoomed page pans it up or down, stopping at
/// its top and bottom, and coasts on when let go. Sideways it swipes
/// instead ([_Drag]); to see a zoomed page's sides, two fingers pan it
/// through the zoom. Not while performing (the page stays put) or while
/// annotating or editing on it, where one finger is the pen's.
extension _VerticalPan on ScoreViewState {
  // InteractiveViewer bounds the entire viewport, including the margins
  // beside the paper. Bound the paper itself, including during inertia.
  void _boundWidthPan() {
    final size = _viewSize;
    if (!_keepsZoom ||
        widget.canvasZoom ||
        widget.layout.fit != FitMode.width ||
        size == null ||
        size.isEmpty) {
      return;
    }
    final m = _zoom.value;
    final t = m.getTranslation();
    final x = clampWidthPan(
      t.x,
      viewport: size.width,
      paperWidth: math.min(size.width, size.height * _aspectAt(widget.page)),
      scale: m.entry(0, 0),
    );
    if (x != t.x) {
      _zoom.value = m.clone()..setTranslationRaw(x, t.y, t.z);
    }
  }

  /// From anywhere on the page, the left and right tap zones too: a tap
  /// there still turns, as a pan only starts once the finger has moved.
  bool _canPanVertically({required bool mouse}) {
    final size = _viewSize;
    return _zoomed &&
        !mouse &&
        widget.enabled &&
        !widget.performing &&
        _fingers <= 1 &&
        size != null &&
        !size.isEmpty;
  }

  /// Moves the page [dy] down (up if negative), within its bounds.
  void _panBy(double dy) {
    if (dy == 0) return;
    _setPanY(_zoom.value.getTranslation().y + dy);
  }

  /// Puts the page's top [y] from where it starts, within its bounds.
  /// False when the bounds held it back.
  bool _setPanY(double y) {
    final size = _viewSize;
    if (size == null) return false;
    final m = _zoom.value;
    final t = m.getTranslation();
    final paper = _paperVerticalBounds(size);
    final held = clampPanY(
      y,
      viewport: size.height,
      scale: m.getMaxScaleOnAxis(),
      paperTop: paper.top,
      paperHeight: paper.height,
      currentY: t.y,
    );
    if ((held - t.y).abs() > 0.01) {
      _zoom.value = m.clone()..setTranslationRaw(t.x, held, t.z);
    }
    return (held - y).abs() < 0.5;
  }

  ({double top, double height}) _paperVerticalBounds(Size size) {
    final padding = widget.twoUp ? _spreadPadding : 0.0;
    final double height;
    if (widget.twoUp) {
      final pages = spreadPages(
        widget.page,
        _pageCount,
        alternate: widget.layout.alternate,
        offset: widget.alternateOffset,
      );
      final aspects = [for (final p in pages) _scorePage(p).aspect];
      // A last page alone is sized as if beside a twin ([spreadBlankAt]).
      if (pages.length == 1 && _pageCount > 1) aspects.add(aspects.first);
      height = spreadHeight(
        aspects,
        Size(size.width - 2 * padding, size.height - 2 * padding),
        _spreadGap,
      );
    } else {
      height = math.min(
        size.height,
        size.width / _scorePage(widget.page).aspect,
      );
    }
    final alignment = GeneralSettings.shared.pageAlign.alignment.y;
    final top =
        padding + (size.height - 2 * padding - height) * (alignment + 1) / 2;
    return (top: top, height: height);
  }

  /// Let go at [speed] (px/s down): coast on and slow to a stop, or stop
  /// at the page's top or bottom. The page keeps the zoom it ends at.
  void _coastFrom(double speed) {
    if (speed.abs() < 50 ||
        (GeneralSettings.shared.reduceMotion || Motion.reduced)) {
      return _saveZoom();
    }
    final start = _zoom.value.getTranslation().y;
    final page = widget.page;
    final document = widget.document;
    final piece = widget.pieceRevision;
    _coast.value = start;
    _coast
        .animateWith(ClampingScrollSimulation(position: start, velocity: speed))
        .whenCompleteOrCancel(() {
          if (mounted &&
              widget.page == page &&
              identical(widget.document, document) &&
              widget.pieceRevision == piece) {
            _saveZoom();
          }
        });
  }

  /// Each frame of the coast; it ends at the page's top or bottom.
  void _coastTick() {
    if (!_coast.isAnimating) return;
    if (!_setPanY(_coast.value)) _coast.stop();
  }
}
