part of 'ink_canvas.dart';

/// How far above a finger (logical pixels) the stamp being aimed rises
/// once the finger slides, so the finger doesn't hide where it lands.
/// Only for big stamps: a small one gets the magnifier instead and lands
/// right under the fingertip, where the magnifier's tail points.
const _lift = 56.0;

/// The Stamps tool, and resizing a selection: aiming a stamp before it's
/// placed, and dragging the selection's corner grip.
extension _Stamp on _InkCanvasState {
  /// The color new stamps get, chosen in the stamps card's tray.
  Color get _stampColor => StampPrefs.shared.color;

  /// The selection's resize grip shows (Select › Ink, or the Stamps tool
  /// with a stamp tapped).
  bool get _handleShown =>
      _s.inkPage == widget.page &&
      _s.inkSelection.isNotEmpty &&
      !_s.printed &&
      // One selected note has handles of its own.
      _textHandles == null &&
      (_s.tool == AnnotationTool.select || _s.tool == AnnotationTool.stamps);

  /// The Stamps tool's press: grip, selection, a placed stamp (picked up
  /// to drag or tap), or empty page (clears a selection, or starts aiming
  /// a new stamp).
  void _stampDown(PointerDownEvent e, Offset at, Size size) {
    if (_startResize(e.localPosition, size)) return;
    final sel = _s.inkSelection;
    if (_s.inkPage == widget.page &&
        sel.isNotEmpty &&
        _selectionBounds().inflate(0.01).contains(at)) {
      _moveFrom = at;
      return;
    }
    if (_grab(at)) return;
    if (sel.isNotEmpty) {
      _s.update(() => _s.inkSelection = {});
      if (_stylus) _droppedStylus = _pointer;
      _pointer = null;
      return;
    }
    _set(() {
      _aimDown = e.localPosition;
      _aimTouch = e.kind == PointerDeviceKind.touch;
    });
    _loupeOn = _wantsLoupe(at, size);
    _aimAt(at, e.localPosition, size);
  }

  /// A finger aiming a stamp at [at] gets the magnifier: the stamp is
  /// small on screen, and there's an overlay to show the magnifier in.
  bool _wantsLoupe(Offset at, Size size) {
    if (!_aimTouch || Overlay.maybeOf(context) == null) return false;
    final box = context.findRenderObject() as RenderBox?;
    final ink = _stampItems(at);
    if (box == null || ink.isEmpty) return false;
    var b = ink.first.boundsOn(_aspect);
    for (final i in ink.skip(1)) {
      b = b.expandToInclude(i.boundsOn(_aspect));
    }
    return _smallOnScreen(b, size, box);
  }

  /// A finger dragging placed stamps gets the magnifier too, when they're
  /// small on screen (the Stamps tool, or Select holding only stamps).
  bool _wantsMoveLoupe(PointerEvent e, Size size) {
    if (e.kind != PointerDeviceKind.touch ||
        Overlay.maybeOf(context) == null ||
        !_loupeTool) {
      return false;
    }
    final items = _pageInk;
    final sel = _s.inkSelection;
    if (sel.isEmpty ||
        sel.any((n) => n >= items.length || items[n].kind != InkKind.stamp)) {
      return false;
    }
    final box = context.findRenderObject() as RenderBox?;
    return box != null && _smallOnScreen(_selectionBounds(), size, box);
  }

  /// The tools the magnifier shows with.
  bool get _loupeTool =>
      _s.tool == AnnotationTool.stamps || _s.tool == AnnotationTool.select;

  /// [b] (page fractions) is smaller than [loupeMaxStamp] on screen, both
  /// ways.
  bool _smallOnScreen(Rect b, Size size, RenderBox box) {
    final onScreen = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Rect.fromLTRB(
        b.left * size.width,
        b.top * size.height,
        b.right * size.width,
        b.bottom * size.height,
      ),
    );
    return onScreen.width < loupeMaxStamp && onScreen.height < loupeMaxStamp;
  }

  /// Moves the magnifier to landing point [at] (page fractions), unless
  /// it has moved less than [loupeStep].
  void _showLoupe(Offset at, Size size) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final m = box.getTransformTo(null);
    final spot = MatrixUtils.transformPoint(
      m,
      Offset(at.dx * size.width, at.dy * size.height),
    );
    final last = _loupe.value;
    if (last != null && (spot - last).distance < loupeStep) return;
    final over = _carrier.over;
    _pageRect =
        (over == null ? null : PagesShown.visibleRect(over.context)) ??
        MatrixUtils.transformRect(m, Offset.zero & size);
    _loupe.value = spot;
    if (!_loupePortal.isShowing) _loupePortal.show();
  }

  void _hideLoupe() {
    _loupeOn = false;
    _loupe.value = null;
    if (_loupePortal.isShowing) _loupePortal.hide();
  }

  /// The magnifier, in the overlay over the reader, below its controls
  /// and inside the safe area.
  Widget _loupeLayer(BuildContext context) => ValueListenableBuilder(
    valueListenable: _loupe,
    builder: (context, spot, _) {
      if (spot == null || !_loupeTool) {
        return const SizedBox.shrink();
      }
      final media = MediaQuery.of(context);
      final pad = media.padding;
      return StampLoupe(
        spot: spot,
        page: _pageRect,
        area: Rect.fromLTRB(
          pad.left,
          math.max(pad.top, _s.topInset),
          media.size.width - pad.right,
          media.size.height - pad.bottom,
        ),
        preferRight: StylusPrefs.shared.leftHanded,
      );
    },
  );

  /// Moves the stamp being aimed: with a finger it rises above it as it
  /// slides (unless the magnifier shows).
  void _aimAt(Offset at, Offset local, Size size) {
    final down = _aimDown;
    if (down == null) return;
    final slid = ((local - down).distance / 24).clamp(0.0, 1.0);
    final lift = _aimTouch && !_loupeOn ? _lift * slid / size.height : 0.0;
    final raw = at - Offset(0, lift);
    final ink = _stampItems(raw);
    if (ink.isEmpty) return;
    _set(() {
      _aim = raw;
      _aimInk = ink;
    });
    _carryTo(ink, raw, raw, faint: true);
    if (_loupeOn) _showLoupe(_aim!, size);
  }

  List<InkItem> _stampItems(Offset at) => stampInk(
    _s.stamp,
    at,
    _stampColor,
    widget.ink.activeLayer.id,
    aspect: _aspect,
  );

  /// The finger lifts: the stamp lands where it was aimed, on whichever
  /// page that is (not when the touch was cancelled).
  void _endAim({required bool place}) {
    final at = _aim;
    final landed = _carrier.end(_s, widget.ink, _aimInk);
    _hideLoupe();
    _set(() {
      _aim = null;
      _aimDown = null;
      _aimInk = const [];
    });
    if (!place || at == null) return;
    final page = landed?.page ?? widget.page;
    final before = widget.ink.on(page).length;
    final placed = landed?.items ?? inkOnPage(_stampItems(at), _aspect);
    widget.ink.setPage(page, [...widget.ink.on(page), ...placed]);
    StampPrefs.shared.used(_s.stamp);
    if (ToolSettings.shared.selectAfterCreate && placed.isNotEmpty) {
      _s.selectPlaced(page, {
        for (var n = before; n < before + placed.length; n++) n,
      });
    }
  }

  /// [local] is on the selection's grip, which shows.
  bool _onGrip(Offset local, Size size) {
    if (!_handleShown) return false;
    final grip = ResizeHandlePainter.at(_selectionBounds(), size);
    return (local - grip).distance <= ResizeHandlePainter.radius + 16;
  }

  /// A press on the selection's grip starts resizing it.
  bool _startResize(Offset local, Size size) {
    if (!_onGrip(local, size)) return false;
    final b = _selectionBounds();
    final c = Offset(b.center.dx * size.width, b.center.dy * size.height);
    _resizeOn = widget.ink.on(widget.page);
    _set(
      () => _resize = (
        centre: b.center,
        down: local,
        from: math.max((local - c).distance, 8),
        before: [..._pageInk],
        started: false,
      ),
    );
    return true;
  }

  /// Grows or shrinks the selection as its grip is dragged from or toward
  /// its middle. It shows as it would land (see `inkPreview`), and lands
  /// when the grip is let go: one drag, one undo step.
  void _resizeTo(Offset local, Size size) {
    final r = _resize;
    if (r == null) return;
    if (!r.started && (local - r.down).distance < _resizeSlop) return;
    final c = Offset(r.centre.dx * size.width, r.centre.dy * size.height);
    final f = (local - c).distance / r.from;
    _s.inkPreview.value = (
      page: widget.page,
      items: scaleChosen(
        r.before,
        _s.inkSelection,
        f,
        aspect: _aspect,
        about: r.centre,
      ),
    );
    _set(
      () => _resize = (
        centre: r.centre,
        down: r.down,
        from: r.from,
        before: r.before,
        started: true,
      ),
    );
  }

  /// The ghost of the stamp being aimed and the grip.
  List<Widget> _stampLayers() => [
    if (_aim != null)
      Opacity(
        opacity: 0.55,
        child: CustomPaint(
          painter: InkPainter(items: _aimInk, tone: _s.tone),
        ),
      ),
    if (_handleShown && _moveFrom == null)
      ListenableBuilder(
        listenable: widget.ink,
        builder: (context, _) =>
            CustomPaint(painter: ResizeHandlePainter(_selectionBounds())),
      ),
  ];
}
