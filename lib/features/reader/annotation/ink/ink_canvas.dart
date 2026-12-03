import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/app_prefs.dart';
import '../annotation_session.dart';
import '../ruler/ruler_guide.dart';
import '../stamps/stamp_snap.dart';
import '../stamps/stamps.dart';
import 'ink_edit.dart';
import 'ink_erase.dart';
import 'ink_model.dart';
import 'ink_painter.dart';
import 'ink_shapes.dart';
import 'ink_text_dialog.dart';
import 'ink_tilt.dart';

part 'ink_canvas_select.dart';
part 'ink_canvas_stamp.dart';
part 'ink_canvas_stroke.dart';

/// Laid over page [page] while marking up with an ink tool: draws with the
/// pen or highlighter (along the ruler, when it shows), rubs out the part of a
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

  /// Fingers on this page, and when the touch drawing went down.
  final Set<int> _touches = {};
  Duration _downAt = Duration.zero;

  /// Select › Ink: dragging the selection moves it by this much.
  Offset? _moveFrom;
  Offset _moveBy = Offset.zero;

  /// The item picked up by pressing on it (see `_grab`), while held.
  int? _grabbed;

  /// This eraser drag has already rubbed something out (its later changes
  /// join the same undo step).
  bool _erasing = false;

  /// The Stamps tool: where the stamp being aimed would land (page
  /// fractions), where the press began (pixels) and whether by finger.
  Offset? _aim;
  Offset? _aimDown;
  bool _aimTouch = false;

  /// Snap guides to draw while placing or moving stamps.
  List<SnapGuide> _guides = const [];

  /// The selection's grip is being dragged: the selection's middle (page
  /// fractions), the grip's first distance from it (pixels), the page's
  /// ink before, and whether a step was made yet.
  ({Offset centre, double from, List<InkItem> before, bool started})? _resize;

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
    return true;
  }

  AnnotationTool? _active;

  /// How this stroke follows the ruler, while it shows.
  RulerLock? _lock;

  /// With the ruler showing: drawing follows its edge or stops at it;
  /// shapes too. A symbol or text placed by an edge sits on it.
  RulerLock? _lockFor(AnnotationTool tool, Offset global) {
    if (!_s.ruler || _s.rulerGuide.centre == null) return null;
    final lock = RulerLock.start(_s.rulerGuide, global);
    return switch (tool) {
      AnnotationTool.pencil ||
      AnnotationTool.highlighter ||
      AnnotationTool.shapes => lock,
      AnnotationTool.stamps || AnnotationTool.text when lock.onEdge => lock,
      _ => null,
    };
  }

  /// Where [e] lands on the page (fractions), after the ruler.
  Offset _point(PointerEvent e, Size size) {
    final lock = _lock;
    final box = context.findRenderObject() as RenderBox?;
    if (lock == null || box == null) return _frac(e.localPosition, size);
    return _frac(box.globalToLocal(lock.apply(e.position)), size);
  }

  void _down(PointerDownEvent e, Size size) {
    if (e.kind == PointerDeviceKind.touch) _touches.add(e.pointer);
    if (_pointer != null) {
      // A second finger straight after the first: a tap with several
      // fingers (undo, redo) or a pinch, not the first finger's stroke.
      if (!_stylus && e.timeStamp - _downAt < _together) _abandon();
      return;
    }
    if (_touches.length > 1 || !_accepts(e)) return;
    _pointer = e.pointer;
    _downAt = e.timeStamp;
    _stylus = e.kind == PointerDeviceKind.stylus;
    if (_stylus) _s.onStylusDown?.call();
    _active = _toolFor(e);
    _lock = _lockFor(_active!, e.position);
    final at = _point(e, size);
    switch (_active!) {
      case AnnotationTool.select:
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
        _pointer = null;
        _addText(at);
        return;
      case AnnotationTool.eraser:
        // A new drag: a new undo step, and the first touch rubs out too.
        _erasing = false;
        _erase(at);
      default:
    }
    setState(() {
      _points
        ..clear()
        ..add(at);
      _pressures.clear();
      _tilts.clear();
      _sample(e);
    });
  }

  void _move(PointerMoveEvent e, Size size) {
    if (e.pointer != _pointer) return;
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
      setState(() => _moveBy = _snapMove(at - from));
      return;
    }
    if (_active == AnnotationTool.eraser) {
      _erase(at);
      return;
    }
    setState(() {
      _points.add(at);
      _sample(e);
    });
  }

  /// Fingers landing this close together are one touch.
  static const _together = Duration(milliseconds: 250);

  /// Drops what the first finger just started, as if it never touched:
  /// its stroke, box or rubbing out. Not once it picked ink up, aimed a
  /// stamp or began a resize.
  void _abandon() {
    if (_moveFrom != null ||
        _aimDown != null ||
        _resize != null ||
        _grabbed != null) {
      return;
    }
    if (_active == AnnotationTool.eraser && _erasing) widget.ink.undo();
    _erasing = false;
    _pointer = null;
    setState(() {
      _points.clear();
      _pressures.clear();
      _tilts.clear();
    });
  }

  void _up(PointerEvent e) {
    _touches.remove(e.pointer);
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_stylus) _s.onStylusUp?.call();
    if (_resize != null) {
      setState(() => _resize = null);
      return;
    }
    if (_aimDown != null) {
      _endAim(place: e is! PointerCancelEvent);
      return;
    }
    if (_moveFrom != null) {
      final moved = _commitMove();
      _dropGrabbed(moved: moved);
      return;
    }
    final item = _current();
    if (_active == AnnotationTool.select) {
      _selectBox();
    } else if (item != null) {
      widget.ink.add(widget.page, item);
    }
    setState(() {
      _points.clear();
      _pressures.clear();
      _tilts.clear();
    });
  }

  /// The second tap of a one-finger double tap: undo what the two taps
  /// drew, and stop annotating.
  void _doubleTapped(PointerEvent e) {
    final mark = _s.doubleTap.up(e);
    if (mark == null) return;
    if (widget.ink.checkpoint() > mark) widget.ink.revertTo(mark);
    _s.onDoubleTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final selecting = _s.tool == AnnotationTool.select;
        final selected = _s.inkPage == widget.page ? _s.inkSelection : <int>{};
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            _s.doubleTap.down(e, widget.ink.checkpoint());
            if (selecting && _s.copiedInk != null) {
              _paste(_frac(e.localPosition, size));
              _s.update(() => _s.copiedInk = null);
              return;
            }
            _down(e, size);
          },
          onPointerMove: (e) {
            // Resizing, moving or dragging picked-up ink isn't a tap,
            // however little it moved.
            final handling =
                _resize != null || _moveFrom != null || _grabbed != null;
            _s.doubleTap.move(e, spoil: handling);
            _move(e, size);
          },
          onPointerUp: (e) {
            _up(e);
            _doubleTapped(e);
          },
          onPointerCancel: (e) {
            _up(e);
            _doubleTapped(e);
          },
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
                    ),
                  ),
                ),
              CustomPaint(
                painter: InkPainter(
                  items: const [],
                  extra: _active == AnnotationTool.select ? null : _current(),
                ),
              ),
              if (selecting && _points.length > 1 && _moveFrom == null)
                CustomPaint(
                  painter: SelectionBoxPainter(
                    Rect.fromPoints(_points.first, _points.last),
                  ),
                ),
              ..._stampLayers(),
            ],
          ),
        );
      },
    );
  }
}
