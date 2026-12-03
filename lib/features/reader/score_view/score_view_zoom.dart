part of 'score_view.dart';

/// Zoom in the paged view. A single page keeps the zoom it was left at
/// ([ScoreView.pageZoom]), so it looks the same each time it comes round.
/// Fit Height starts zoomed until the page fills the screen's height; pan
/// to see its sides. A [ScoreLayout.tallPage] starts zoomed until it fills
/// the width, at its top.
extension _Zoom on ScoreViewState {
  /// Zoom is kept per page only for single pages turned whole.
  bool get _keepsZoom =>
      !widget.twoUp &&
      !widget.layout.halfView &&
      !widget.scrollMode &&
      widget.reflow == null;

  /// Smallest pinch: below the fit only with Settings › Zoom out past fit.
  double get _minScale => GeneralSettings.shared.zoomOut ? 0.5 : 1;

  /// The zoom a page starts at: none, or for Fit Height the scale that
  /// makes it as tall as the screen, centred across. Its top starts where
  /// Settings › Page alignment put it.
  Matrix4 _baseZoom() =>
      _keepsZoom ? _fitZoom(widget.layout, _viewSize) : Matrix4.identity();

  Matrix4 _fitZoom(ScoreLayout layout, Size? size) {
    if (size == null || size.isEmpty) return Matrix4.identity();
    if (layout.tallPage) return _widthZoom(size);
    if (layout.fit != FitMode.height) return Matrix4.identity();
    final h = size.width / ScorePage.aspectRatio;
    // Already as tall as the screen (landscape): nothing to do.
    if (h >= size.height - 1) return Matrix4.identity();
    final s = size.height / h;
    final y = GeneralSettings.shared.pageAlign.alignment.y;
    final top = (size.height - h) * (y + 1) / 2;
    return Matrix4.identity()
      ..translateByDouble(size.width / 2 * (1 - s), -s * top, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  /// A page as wide as [size], its top at the top of the screen.
  Matrix4 _widthZoom(Size size) {
    final w = size.height * ScorePage.aspectRatio;
    // Already as wide as the screen (upright): nothing to do.
    if (w >= size.width - 1) return Matrix4.identity();
    final s = size.width / w;
    return Matrix4.identity()
      ..translateByDouble(size.width / 2 * (1 - s), 0, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  /// A turn on a [ScoreLayout.tallPage]: down (or up) the page a screen at
  /// a time, stopping at its split line with half-page turns. False at the
  /// page's end, where the turn goes to the next page. The page glides
  /// there, as a turn does in Scroll mode (it jumps with Reduce motion);
  /// a turn before it arrives goes on from where it was heading.
  bool _stepTallPage(int dir) {
    final size = _viewSize;
    if (size == null || !widget.layout.tallPage) return false;
    final m = _zoom.value;
    final scale = m.getMaxScaleOnAxis();
    final shown =
        scale * math.min(size.height, size.width / ScorePage.aspectRatio);
    final split = widget.layout.split(widget.page) * shown;
    final y = m.getTranslation().y;
    final target = scrollTurnTarget(
      offset: -(_tallMove?.to ?? y),
      viewport: size.height,
      max: math.max(0, shown - size.height),
      stops: [0, if (widget.layout.halfTurns) split],
      dir: dir,
    );
    if (target == null) return false;
    _coast.stop();
    _stopTallStep();
    if (GeneralSettings.shared.reduceMotion) {
      _setTallY(-target);
      return true;
    }
    _tallMove = (from: y, to: -target);
    _tallStep.forward(from: 0);
    return true;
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

  /// The zoom page [page] shows at: its own, else the fit's.
  Matrix4 _zoomFor(int page) {
    final size = _viewSize;
    final saved = _keepsZoom ? widget.pageZoom?.call(page) : null;
    if (saved == null || size == null) return _baseZoom();
    return saved.matrix(size);
  }

  Matrix4 _neighbourZoom(ScoreNeighbour? piece) {
    final size = _viewSize;
    if (piece == null || size == null || piece.twoUp || piece.layout.halfView) {
      return Matrix4.identity();
    }
    return piece.zoom?.matrix(size) ?? _fitZoom(piece.layout, size);
  }

  void _applyZoom() {
    // A page coasting or stepping up or down stops where the new zoom
    // puts it.
    _coast.stop();
    _stopTallStep();
    _zoom.value = _zoomFor(widget.page);
    _settleSharpness();
  }

  /// The page showing is drawn as sharp as the zoom it settled at needs
  /// ([PageSharpness]). Not while a pinch or pan is moving it.
  void _settleSharpness() =>
      _sharp.value = PageSharpness.forZoom(_zoom.value.getMaxScaleOnAxis());

  /// Zoomed away from where the page starts.
  bool get _offBase => !_near(_zoom.value, _baseZoom());

  /// After a pinch or pan: keep the page's zoom (none when back at the
  /// fit's).
  void _saveZoom() {
    _settleSharpness();
    final size = _viewSize;
    final save = widget.onZoomed;
    if (!_keepsZoom || save == null || size == null) return;
    save(widget.page, _offBase ? PageZoom.of(_zoom.value, size) : null);
  }

  /// The paged view was laid out at [size]: on the first layout and after
  /// a resize or rotation, show the page at its zoom for the new size.
  void _laidOut(Size size) {
    if (size == _viewSize) return;
    _viewSize = size;
    _scheduleDrawAhead();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyZoom();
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
