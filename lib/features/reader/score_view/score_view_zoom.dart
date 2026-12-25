part of 'score_view.dart';

/// Zoom in the paged view. A single page keeps the zoom it was left at
/// ([ScoreView.pageZoom]), so it looks the same each time it comes round.
/// A [ScoreLayout.tallPage] starts zoomed until it fills the width, at its
/// top.
extension _Zoom on ScoreViewState {
  /// Zoom is kept per page only for single pages turned whole.
  bool get _keepsZoom =>
      !widget.twoUp &&
      !widget.layout.halfView &&
      !widget.scrollMode &&
      widget.reflow == null;

  /// Smallest pinch: below the fit only with Settings › Zoom out past fit.
  /// In Fit width that's the width: a page narrower than the screen
  /// doesn't pinch back out to the whole page.
  double get _minScale => widget.canvasZoom
      ? 0.25
      : GeneralSettings.shared.zoomOut
      ? 0.5
      : _fitScale(_aspectAt(widget.page));

  /// The fit's scale for a page of [aspect]: 1, or more for a
  /// [ScoreLayout.tallPage] made as wide as the screen.
  double _fitScale(double aspect) => _keepsZoom
      ? _fitZoom(widget.layout, _viewSize, aspect).getMaxScaleOnAxis()
      : 1;

  /// The zoom a page starts at: none, or for a [ScoreLayout.tallPage] as
  /// wide as the screen, at its top.
  Matrix4 _baseZoom() => _keepsZoom
      ? _fitZoom(widget.layout, _viewSize, _aspectAt(widget.page))
      : Matrix4.identity();

  /// The fit's zoom for a page of [aspect] (width over height) in [size].
  Matrix4 _fitZoom(ScoreLayout layout, Size? size, double aspect) {
    if (size == null || size.isEmpty || !layout.tallPage) {
      return Matrix4.identity();
    }
    return _widthZoom(size, aspect);
  }

  /// A page as wide as [size], its top at the top of the screen.
  Matrix4 _widthZoom(Size size, double aspect) {
    final w = size.height * aspect;
    // Already as wide as the screen: nothing to do.
    if (w >= size.width - 1) return Matrix4.identity();
    final s = size.width / w;
    return Matrix4.identity()
      ..translateByDouble(size.width / 2 * (1 - s), 0, 0, 1)
      ..scaleByDouble(s, s, s, 1);
  }

  /// A turn on a [ScoreLayout.tallPage]: down (or up) the page a screen at
  /// a time, stopping at its split line with half-page turns. False at the
  /// page's end, where the turn goes to the next page. The page glides
  /// there, as a turn does in Scroll mode (it jumps with Reduce motion);
  /// a turn before it arrives goes on from where it was heading.
  bool _stepTallPage(int dir) {
    final tall = _tallExtent();
    if (tall == null) return false;
    final l = widget.layout;
    final target = _turnTarget(
      offset: tall.offset,
      viewport: tall.viewport,
      max: tall.max,
      stops: [
        0,
        if (l.halfTurns)
          if (l.stopOf(widget.page) case final s?) s * tall.shown,
      ],
      dir: dir,
      lines: () => _linesOn(widget.page, 0, tall.shown),
    );
    if (target == null) return false;
    _glideTall(target);
    return true;
  }

  /// Whether a turn on page [page], as it comes in, steps down (or up) it
  /// before leaving it ([_stepTallPage]).
  bool _tallStepsOn(int page, int dir) {
    final size = _viewSize;
    if (size == null || !widget.layout.tallPage) return false;
    final m = _zoomFor(page);
    final shown =
        m.getMaxScaleOnAxis() *
        math.min(size.height, size.width / _aspectAt(page));
    final max = shown - size.height;
    final offset = -m.getTranslation().y;
    return max > 1 && (dir > 0 ? offset < max - 1 : offset > 1);
  }

  /// A [ScoreLayout.tallPage]: how far down it is (where a step under way
  /// is heading), the screen's height, how far down it can go, and its
  /// height on screen, drawn at [aspect] (its own). Null for other pages.
  ({double offset, double viewport, double max, double shown})? _tallExtent([
    double? aspect,
  ]) {
    final size = _viewSize;
    if (size == null || !widget.layout.tallPage) return null;
    final m = _zoom.value;
    aspect ??= _aspectAt(widget.page);
    final shown =
        m.getMaxScaleOnAxis() * math.min(size.height, size.width / aspect);
    return (
      offset: -(_tallMove?.to ?? m.getTranslation().y),
      viewport: size.height,
      max: math.max(0, shown - size.height),
      shown: shown,
    );
  }

  /// Moves a tall page so [target] px of it are above the screen: it
  /// glides there, or jumps with Reduce motion.
  void _glideTall(double target) {
    _coast.stop();
    _stopTallStep();
    if (GeneralSettings.shared.reduceMotion || Motion.reduced) {
      return _setTallY(-target);
    }
    _tallMove = (from: _zoom.value.getTranslation().y, to: -target);
    _tallStep.forward(from: 0);
  }

  void _tallStepTick() {
    final move = _tallMove;
    if (move == null) return;
    final v = Curves.easeOutCubic.transform(_tallStep.value);
    _setTallY(move.from + (move.to - move.from) * v);
    if (_tallStep.isCompleted) _tallMove = null;
  }

  /// A tall page's step stops where it is (a finger, a new zoom).
  void _stopTallStep() {
    _tallStep.stop();
    _tallMove = null;
  }

  void _setTallY(double y) {
    final m = _zoom.value;
    final t = m.getTranslation();
    _zoom.value = m.clone()..setTranslationRaw(t.x, y, t.z);
  }

  /// The zoom page [page] shows at: its own, else the fit's for its shape.
  Matrix4 _zoomFor(int page) {
    final size = _viewSize;
    if (!_keepsZoom) return Matrix4.identity();
    final saved = widget.pageZoom?.call(page);
    return _savedOrFit(saved, _fitZoom(widget.layout, size, _aspectAt(page)));
  }

  /// A page's [saved] zoom, or [fit] without one. One kept while Fit
  /// screen or Zoom out past fit was on can be smaller than the fit allows
  /// now: it shows at the fit instead.
  Matrix4 _savedOrFit(PageZoom? saved, Matrix4 fit) {
    final size = _viewSize;
    if (saved == null || size == null) return fit;
    final m = saved.matrix(size);
    final allowed =
        GeneralSettings.shared.zoomOut ||
        m.getMaxScaleOnAxis() >= fit.getMaxScaleOnAxis() - 0.01;
    return allowed ? m : fit;
  }

  /// Page [page]'s width over height as it shows, cropped.
  double _aspectAt(int page) => shownAspect(
    pageAspect(widget.document, page),
    widget.pageCrop?.call(page).rect,
  );

  /// The zoom a neighbouring piece's first spread shows at.
  Matrix4 _neighbourZoom(ScoreNeighbour? piece) {
    final size = _viewSize;
    if (piece == null || size == null || piece.twoUp || piece.layout.halfView) {
      return Matrix4.identity();
    }
    return _savedOrFit(
      piece.zoom,
      _fitZoom(piece.layout, size, piece.aspectOf(piece.first)),
    );
  }

  /// How far down its page (a share of the page's height) the top of the
  /// screen is on a [ScoreLayout.tallPage]; null at its top or on others.
  /// [aspect] is the shape the page still shows at, if it just changed.
  double? _tallPlace([double? aspect]) {
    final tall = _tallExtent(aspect);
    if (tall == null || tall.shown <= 0 || tall.offset <= 0) return null;
    return tall.offset / tall.shown;
  }

  /// A [ScoreLayout.tallPage] has another shape than its zoom was set for
  /// (a crop undone, or synced in). Annotating keeps its canvas zoom.
  bool get _reshaped =>
      widget.layout.tallPage &&
      !widget.canvasZoom &&
      _zoomAspect != null &&
      _zoomAspect != _aspectAt(widget.page);

  /// Shows the page at its zoom. [place] ([_tallPlace]) keeps a page that
  /// stays on screen where it was, instead of back at its top.
  void _applyZoom({double? place}) {
    // A page coasting or stepping up or down stops where the new zoom
    // puts it.
    _coast.stop();
    _stopTallStep();
    _zoomAspect = _aspectAt(widget.page);
    _zoom.value = _zoomFor(widget.page);
    if (place != null) {
      if (_tallExtent() case final tall?) {
        _setTallY(-(place * tall.shown).clamp(0.0, tall.max));
      }
    }
    _settleSharpness();
  }

  /// The page showing is drawn as sharp as the zoom it settled at needs
  /// ([PageSharpness]). Not while a pinch or pan is moving it.
  void _settleSharpness() {
    final sharp = PageSharpness.forZoom(_zoom.value.getMaxScaleOnAxis());
    if (sharp == _sharp.value) return;
    _sharp.value = sharp;
    // The pages showing are planned at their new sharpness too.
    _scheduleDrawAhead();
  }

  /// Zoomed away from where the page starts.
  bool get _offBase => !_near(_zoom.value, _baseZoom());

  /// After a pinch or pan: keep the page's zoom (none when back at the
  /// fit's).
  void _saveZoom() {
    _settleSharpness();
    final size = _viewSize;
    final save = widget.onZoomed;
    // Annotating zooms the page as a canvas, not kept ([canvasZoom]).
    if (!_keepsZoom || widget.canvasZoom || save == null || size == null) {
      return;
    }
    save(widget.page, _offBase ? PageZoom.of(_zoom.value, size) : null);
  }

  /// The paged view was laid out at [size]: on the first layout and after
  /// a resize or rotation, show the page at its zoom for the new size, as
  /// far down it as it was.
  void _laidOut(Size size) {
    if (size == _viewSize) return;
    // Laid out again before the zoom followed the last size: from then.
    _resizedFrom ??= (page: widget.page, place: _tallPlace());
    _viewSize = size;
    _scheduleDrawAhead();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final from = _resizedFrom;
      _resizedFrom = null;
      if (!mounted) return;
      _applyZoom(place: from?.page == widget.page ? from?.place : null);
    });
  }
}

/// The same zoom, give or take a hundredth of scale and half a pixel.
bool _near(Matrix4 a, Matrix4 b) {
  for (var i = 0; i < 16; i++) {
    // 12–14 hold the translation, in pixels.
    final tolerance = i >= 12 ? 0.5 : 0.01;
    if ((a.storage[i] - b.storage[i]).abs() > tolerance) return false;
  }
  return true;
}
