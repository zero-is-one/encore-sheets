part of 'ink_canvas.dart';

/// How far above a finger (logical pixels) the stamp being aimed rises
/// once the finger slides, so the finger doesn't hide where it lands.
/// Only for big stamps: a small one gets the magnifier instead and lands
/// right under the fingertip, where the magnifier's tail points.
const _lift = 56.0;

/// The Stamps tool, and resizing a selection: aiming a stamp before it's
/// placed (and the magnifier, also for a small selection being moved),
/// and dragging the selection's corner grip.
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
    if (!_aimTouch) return false;
    final ink = _stampItems(at);
    if (ink.isEmpty) return false;
    var b = ink.first.boundsOn(_aspect);
    for (final i in ink.skip(1)) {
      b = b.expandToInclude(i.boundsOn(_aspect));
    }
    return _smallOnScreen(b, size);
  }

  /// A finger dragging a selection small on screen gets the magnifier
  /// too, on the selection's middle: it shows where the ink lands, as
  /// when placing a stamp.
  bool _wantsMoveLoupe(Size size) =>
      _touchPress && _smallOnScreen(_selectionBounds(), size);

  /// [b] (page fractions) is smaller on screen than [loupeMaxStamp] both
  /// ways, and there's an overlay to show the magnifier in.
  bool _smallOnScreen(Rect b, Size size) {
    if (Overlay.maybeOf(context) == null) return false;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return false;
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
    _pageRect = MatrixUtils.transformRect(m, Offset.zero & size);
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
      // Aiming a stamp, or moving a small selection.
      if (spot == null ||
          (_s.tool != AnnotationTool.stamps && _moveFrom == null)) {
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
    if (_loupeOn) _showLoupe(_aim!, size);
  }

  List<InkItem> _stampItems(Offset at) => stampInk(
    _s.stamp,
    at,
    _stampColor,
    AnnotationSession.activeLayerId,
    aspect: _aspect,
  );

  /// The finger lifts: the stamp lands where it was aimed (not when the
  /// touch was cancelled).
  void _endAim({required bool place}) {
    final at = _aim;
    _hideLoupe();
    _set(() {
      _aim = null;
      _aimDown = null;
      _aimInk = const [];
    });
    if (!place || at == null) return;
    final before = widget.ink.on(widget.page).length;
    final placed = _stampItems(at);
    widget.ink.setPage(widget.page, [...widget.ink.on(widget.page), ...placed]);
    StampPrefs.shared.used(_s.stamp);
    if (ToolSettings.shared.selectAfterCreate && placed.isNotEmpty) {
      _s.selectPlaced(widget.page, {
        for (var n = before; n < before + placed.length; n++) n,
      });
    }
  }

  /// A press on the selection's grip starts resizing it.
  bool _startResize(Offset local, Size size) {
    if (!_handleShown) return false;
    final b = _selectionBounds();
    final grip = ResizeHandlePainter.at(b, size);
    if ((local - grip).distance > ResizeHandlePainter.radius + 16) {
      return false;
    }
    final c = Offset(b.center.dx * size.width, b.center.dy * size.height);
    _set(
      () => _resize = (
        centre: b.center,
        from: math.max((local - c).distance, 8),
        before: [...widget.ink.on(widget.page)],
        started: false,
      ),
    );
    return true;
  }

  /// Grows or shrinks the selection as its grip is dragged from or toward
  /// its middle; one drag is one undo step.
  void _resizeTo(Offset local, Size size) {
    final r = _resize;
    if (r == null) return;
    final c = Offset(r.centre.dx * size.width, r.centre.dy * size.height);
    final f = (local - c).distance / r.from;
    widget.ink.setPage(
      widget.page,
      scaleChosen(
        r.before,
        _s.inkSelection,
        f,
        aspect: _aspect,
        about: r.centre,
      ),
      join: r.started,
    );
    if (!r.started) {
      _resize = (
        centre: r.centre,
        from: r.from,
        before: r.before,
        started: true,
      );
    }
  }

  /// The ghost of the stamp being aimed and the grip.
  List<Widget> _stampLayers() => [
    if (_aim != null)
      Opacity(
        opacity: 0.55,
        child: CustomPaint(painter: InkPainter(items: _aimInk)),
      ),
    if (_handleShown && _moveFrom == null)
      ListenableBuilder(
        listenable: widget.ink,
        builder: (context, _) =>
            CustomPaint(painter: ResizeHandlePainter(_selectionBounds())),
      ),
  ];
}
