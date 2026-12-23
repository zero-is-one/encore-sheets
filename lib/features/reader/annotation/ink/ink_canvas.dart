import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../settings/app_prefs.dart';
import '../../settings/general_settings.dart';
import '../../settings/stylus_actions.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import '../layers/score_layers.dart';
import '../rail/text_look.dart';
import '../rail/tool_settings.dart';
import '../ruler/ruler_guide.dart';
import '../stamps/resize_handle.dart';
import '../stamps/stamps.dart';
import 'ink_edit.dart';
import 'ink_erase.dart';
import 'ink_hover.dart';
import 'ink_lasso.dart';
import 'ink_live_stroke.dart';
import 'ink_model.dart';
import 'ink_page_space.dart';
import 'ink_painter.dart';
import 'ink_shapes.dart';
import 'ink_text_dialog.dart';
import 'ink_text_metrics.dart';
import 'ink_tilt.dart';
import 'stamp_loupe.dart';
import 'text_edit.dart';
import 'text_editor.dart';

part 'ink_canvas_hover.dart';
part 'ink_canvas_layer.dart';
part 'ink_canvas_select.dart';
part 'ink_canvas_stamp.dart';
part 'ink_canvas_stroke.dart';
part 'ink_canvas_text.dart';

/// Laid over page [page] while marking up with an ink tool: draws with the
/// saved pen in hand (along the ruler, when it shows), rubs out the part of a
/// stroke under the eraser (text and symbols go whole), drags out shapes,
/// places stamps and text, and boxes ink with Select › Ink. Pressing on
/// placed ink picks it up to drag it: any ink with Select, text and
/// symbols with the Text and Symbols tools (a tap on text with the Text
/// tool edits it). Stylus pressure varies the width, and (when on) tilt
/// shades pen strokes like a pencil. With a stylus in use and "Finger
/// draws" off, fingers are ignored.
class InkCanvas extends StatefulWidget {
  const InkCanvas({
    required this.session,
    required this.ink,
    required this.page,
    super.key,
  });

  final AnnotationSession session;
  final ScoreInk ink;
  final int page;

  /// A stylus has touched the screen this run (fingers may then be ignored).
  static bool stylusSeen = false;

  @override
  State<InkCanvas> createState() => _InkCanvasState();
}

class _InkCanvasState extends State<InkCanvas> {
  final List<Offset> _points = [];
  final List<double> _pressures = [];
  final List<double> _tilts = [];
  int? _pointer;
  bool _stylus = false;

  /// The stylus whose press is done with (another touch dropped its stroke,
  /// or it let a stamp go), until it lifts.
  int? _droppedStylus;

  /// Fingers on this page, and when the touch drawing went down.
  final Set<int> _touches = {};
  Duration _downAt = Duration.zero;

  /// Select › Ink: dragging the selection moves it by this much.
  Offset? _moveFrom;
  Offset _moveBy = Offset.zero;

  /// Where the press drawing went down, on screen (global pixels).
  Offset _pressedAt = Offset.zero;

  /// The page's width over height, for how far down it text and stamps
  /// reach.
  double get _aspect => widget.ink.aspectOn(widget.page);

  /// The item picked up by pressing on it (see `_grab`), while held.
  int? _grabbed;

  /// Select's last tap on an item: which item, and when it lifted (see
  /// `_selectTap`).
  ({int item, Duration at})? _lastTap;

  /// A press away from the note being typed: lifting ends the note (a
  /// second finger, a pinch, doesn't).
  bool _finishOnUp = false;

  /// Select with ink copied: where the press pasting it went down. Lifting
  /// pastes (a second finger, a pinch, doesn't).
  Offset? _pasteAt;

  /// The Stamps tool: where the stamp being aimed would land (page
  /// fractions), where the press began (pixels) and whether by finger.
  Offset? _aim;
  Offset? _aimDown;
  bool _aimTouch = false;

  /// The stamp being aimed, as it would land at [_aim].
  List<InkItem> _aimInk = const [];

  /// The stamp magnifier: on for this aim or drag (a finger, small stamps),
  /// the landing point it shows (global) and the page's rectangle (global).
  bool _loupeOn = false;
  final _loupe = ValueNotifier<Offset?>(null);
  final _loupePortal = OverlayPortalController();
  Rect _pageRect = Rect.zero;

  /// Ticks as the stroke, trail, box or lasso being drawn grows: those
  /// layers repaint without the canvas being built again.
  final _drawn = ValueNotifier<int>(0);

  /// The freehand stroke being drawn, painted as it grows.
  LiveStroke? _liveStroke;

  /// A pen or mouse held over the page, and what it would do there.
  late final _hover = InkHover(_hoverMark);

  @override
  void initState() {
    super.initState();
    _joinTouches();
  }

  @override
  void didUpdateWidget(InkCanvas old) {
    super.didUpdateWidget(old);
    _dropOutdatedResize(building: true);
    if (identical(old.session, _s)) return;
    old.session.touches.leave(this);
    _joinTouches();
  }

  @override
  void dispose() {
    _s.touches.leave(this);
    _hover.dispose();
    _loupe.dispose();
    _drawn.dispose();
    // Dropped mid-resize: what was dragged so far lands, once the tree is
    // no longer being taken down.
    if (_resize != null || _textResize != null) {
      final ink = widget.ink;
      final page = widget.page;
      final on = _resizeOn;
      final preview = _s.inkPreview;
      final shown = preview.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (shown == null || !identical(preview.value, shown)) return;
        preview.value = null;
        if (identical(ink.on(page), on)) ink.setPage(page, shown.items);
      });
      // The finger still down goes on sending its moves here.
      _letGoResize();
    }
    super.dispose();
  }

  /// The selection's grip is being dragged: the selection's middle (page
  /// fractions), where the press began and its distance from there (pixels),
  /// the page's ink before, and whether a step was made yet.
  ({
    Offset centre,
    Offset down,
    double from,
    List<InkItem> before,
    bool started,
  })?
  _resize;

  /// A handle of the one selected note is being dragged (see
  /// `_startTextResize`).
  _TextResize? _textResize;

  /// The page's ink as a resize being dragged began on it.
  List<InkItem>? _resizeOn;

  AnnotationSession get _s => widget.session;

  void _set(VoidCallback change) => setState(change);

  Offset _frac(Offset local, Size size) =>
      Offset(local.dx / size.width, local.dy / size.height);

  bool _accepts(PointerEvent e) {
    final stylus =
        e.kind == PointerDeviceKind.stylus ||
        e.kind == PointerDeviceKind.invertedStylus;
    if (stylus) InkCanvas.stylusSeen = true;
    if (!stylus &&
        e.kind == PointerDeviceKind.touch &&
        InkCanvas.stylusSeen &&
        !StylusPrefs.shared.fingerDraws) {
      return false;
    }
    // A right or middle click isn't drawing.
    return e.kind != PointerDeviceKind.mouse || e.buttons & kPrimaryButton != 0;
  }

  AnnotationTool? _active;

  /// The saved pen this stroke draws with in place of the pen in hand (the
  /// stylus's Highlighter button), or null.
  NamedPreset? _strokePen;

  /// How this stroke follows the ruler, while it shows.
  RulerLock? _lock;

  void _down(PointerDownEvent e, Size size) {
    final touch = e.kind == PointerDeviceKind.touch;
    if (touch) _touches.add(e.pointer);
    // The other finger of a pinch may be on the page beside this one.
    final besides = _s.touches.down(this, e);
    if (_pointer != null) {
      _pressedToo(e);
      return;
    }
    if (!_accepts(e)) return;
    // Several fingers pinch or tap. A palm resting while "Finger draws" is
    // off is no finger: the stylus writes beside it, and beside fingers on
    // another page.
    if (touch && (besides || _s.touches.fingers > 1)) return;
    if (_touches.length > 1 && StylusPrefs.shared.fingerDraws) return;
    // Picking a color from the page, also for the note being typed.
    if (_s.onPickColor case final pick?) {
      _pickColor(_frac(e.localPosition, size), pick);
      return;
    }
    if (_s.textEdit case final edit?) {
      // The editor takes presses on the note; elsewhere a tap only ends it.
      if (edit.page == widget.page &&
          TextEditor.boxOn(
            edit,
            size,
          ).inflate(TextEditor.edge).contains(e.localPosition)) {
        return;
      }
      _pointer = e.pointer;
      _downAt = e.timeStamp;
      _stylus = e.kind == PointerDeviceKind.stylus;
      _finishOnUp = true;
      return;
    }
    // The active layer is hidden: ink put there wouldn't show.
    if (!_layerShown(e.timeStamp)) return;
    _pointer = e.pointer;
    _downAt = e.timeStamp;
    _pressedAt = e.position;
    _stylus = e.kind == PointerDeviceKind.stylus;
    if (_stylus) {
      _s.stylusDown = true;
      _s.onStylusDown?.call();
    }
    if (_undoButton(e)) {
      // The whole press is the undo: it draws nothing.
      _s.undo();
      _pointer = null;
      _s.stylusDown = false;
      if (_stylus) _s.onStylusUp?.call();
      return;
    }
    _active = _toolFor(e);
    _lock = _lockFor(_active!, e.position);
    final at = _point(e, size);
    switch (_active!) {
      case AnnotationTool.select:
        if (_s.copiedInk != null) {
          _pasteAt = _frac(e.localPosition, size);
          return;
        }
        if (_startTextResize(e.localPosition, size)) return;
        if (_startResize(e.localPosition, size)) return;
        final sel = _s.inkSelection;
        if (_s.inkPage == widget.page &&
            sel.isNotEmpty &&
            _selectionBounds().inflate(0.02).contains(at)) {
          _moveFrom = at;
          return;
        }
        if (_grab(at, strokes: true)) return;
        _s.update(() => _s.inkSelection = {});
      case AnnotationTool.stamps:
        _stampDown(e, at, size);
        return;
      case AnnotationTool.text:
        if (_grab(at)) return;
      // A tap places text there; with Auto-size off a drag sets its box.
      case AnnotationTool.eraser:
        // Erasing puts the eraser's options away.
        if (_s.optionsOpen) _s.update(() => _s.optionsOpen = false);
      // Lifting erases (see `_up`): a second finger may still make it a
      // pinch.
      default:
    }
    setState(() {
      _points
        ..clear()
        ..add(at);
      _pressures.clear();
      _tilts.clear();
      _sample(e);
      _liveStroke = _liveFor();
    });
  }

  void _move(PointerMoveEvent e, Size size) {
    if (e.pointer != _pointer || _finishOnUp || _pasteAt != null) return;
    if (_dropOutdatedResize()) return;
    if (_textResize != null) {
      _textResizeTo(e.localPosition, size);
      return;
    }
    if (_resize != null) {
      _resizeTo(e.localPosition, size);
      return;
    }
    final at = _point(e, size);
    if (_aimDown != null) {
      _aimAt(at, e.localPosition, size);
      return;
    }
    if (_moveFrom case final from?) {
      return _moveSelection(e, at - from, size);
    }
    _points.add(at);
    _sample(e);
    // A second point brings up the box or lasso; after that only the
    // layers drawing them repaint.
    if (_points.length == 2) {
      setState(() {});
    } else {
      _drawn.value++;
    }
  }

  void _up(PointerEvent e) {
    _touches.remove(e.pointer);
    _s.touches.up(e);
    _dropOutdatedResize();
    if (e.kind == PointerDeviceKind.stylus) _s.stylusDown = false;
    final cancelled = e is PointerCancelEvent;
    if (e.pointer == _droppedStylus) {
      _droppedStylus = null;
      _s.onStylusUp?.call();
    }
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_stylus) _s.onStylusUp?.call();
    if (_finishOnUp) {
      _finishOnUp = false;
      if (!cancelled) _s.finishText();
      return;
    }
    if (_pasteAt case final at?) {
      _pasteAt = null;
      if (!cancelled) _paste(at);
      return;
    }
    if (_textResize case final r?) {
      _endTextResize();
      if (!r.started && !cancelled) _handleTapped(e);
      return;
    }
    if (_resize case final r?) {
      setState(() => _resize = null);
      _landPreview();
      // A small item's grip covers its middle: a tap there, never dragged,
      // is a tap on the item (for a double tap).
      if (!r.started && !cancelled) _handleTapped(e);
      return;
    }
    if (_aimDown != null) {
      _endAim(place: !cancelled);
      return;
    }
    if (_moveFrom case final from?) {
      _hideLoupe();
      final moved = _commitMove(drop: cancelled);
      _dropGrabbed(tapped: !moved && !cancelled);
      if (!moved && !cancelled) _selectTap(from, e.timeStamp);
      return;
    }
    // A press the system took back (a palm, an edge swipe) leaves nothing.
    final item = _current();
    if (_active == AnnotationTool.select) {
      // Off the ink: the next tap starts afresh, never a double tap.
      _lastTap = null;
      if (!cancelled) _selectBox();
    } else if (_active == AnnotationTool.eraser) {
      if (!cancelled) _erase();
    } else if (_active == AnnotationTool.text) {
      if (!cancelled) _textUp();
    } else if (item != null && !cancelled) {
      widget.ink.add(widget.page, item);
    }
    if (mounted) setState(_clearStroke);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final selected = _s.inkPage == widget.page ? _s.inkSelection : <int>{};
        final listener = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            _down(e, size);
            _hover.pressed(e);
          },
          onPointerHover: _hover.over,
          onPointerMove: (e) => _move(e, size),
          onPointerUp: _lifted,
          onPointerCancel: _lifted,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_moveFrom != null)
                Transform.translate(
                  offset: Offset(
                    _moveBy.dx * size.width,
                    _moveBy.dy * size.height,
                  ),
                  child: CustomPaint(
                    painter: InkPainter(
                      items: [
                        for (final n in selected)
                          if (n < widget.ink.on(widget.page).length)
                            widget.ink.on(widget.page)[n],
                      ],
                      tone: _s.tone,
                      outlined: true,
                    ),
                  ),
                ),
              // The stroke being drawn: its own layer, repainted as it
              // grows (see `_drawn`).
              RepaintBoundary(
                child: CustomPaint(painter: _LivePainter(_paintLive, _drawn)),
              ),
              if (_erasingByDrag)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: EraseTrailPainter(
                      _points,
                      ToolSettings.shared.eraserSize.reach,
                      _points.length,
                      repaint: _drawn,
                    ),
                  ),
                ),
              if (_boxing && _points.length > 1 && _moveFrom == null)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _LivePainter((canvas, size) {
                      if (_points.length < 2) return;
                      SelectionBoxPainter(
                        Rect.fromPoints(_points.first, _points.last),
                      ).paint(canvas, size);
                    }, _drawn),
                  ),
                ),
              if (_lassoing && _points.length > 1 && _moveFrom == null)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: LassoPainter(
                      _points,
                      _points.length,
                      repaint: _drawn,
                    ),
                  ),
                ),
              HoverLayer(_hover.mark),
              ..._stampLayers(),
              ..._textLayers(size),
            ],
          ),
        );
        return OverlayPortal(
          controller: _loupePortal,
          overlayChildBuilder: _loupeLayer,
          child: HoverRegion(hover: _hover, child: listener),
        );
      },
    );
  }
}
