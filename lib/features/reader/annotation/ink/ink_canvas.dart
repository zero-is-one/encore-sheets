import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/app_prefs.dart';
import '../annotation_session.dart';
import '../ruler/ruler_guide.dart';
import '../stamps/stamps.dart';
import 'ink_erase.dart';
import 'ink_model.dart';
import 'ink_painter.dart';
import 'ink_shapes.dart';
import 'ink_text_dialog.dart';
import 'ink_tilt.dart';

part 'ink_canvas_select.dart';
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

  /// Select › Ink: dragging the selection moves it by this much.
  Offset? _moveFrom;
  Offset _moveBy = Offset.zero;

  /// The item picked up by pressing on it (see `_grab`), while held.
  int? _grabbed;

  /// This eraser drag has already rubbed something out (its later changes
  /// join the same undo step).
  bool _erasing = false;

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

  /// The tool for this touch: an inverted stylus (its eraser end) erases,
  /// and the side button does what Settings › Stylus says.
  AnnotationTool _toolFor(PointerEvent e) {
    if (e.kind == PointerDeviceKind.invertedStylus) {
      return AnnotationTool.eraser;
    }
    if (e.buttons & kSecondaryStylusButton != 0) {
      switch (StylusPrefs.shared.button) {
        case 'Eraser':
          return AnnotationTool.eraser;
        case 'Highlighter':
          return AnnotationTool.highlighter;
        case 'Undo':
          widget.ink.undo();
      }
    }
    return _s.tool;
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
    if (_pointer != null || !_accepts(e)) return;
    _pointer = e.pointer;
    _stylus = e.kind == PointerDeviceKind.stylus;
    if (_stylus) _s.onStylusDown?.call();
    _active = _toolFor(e);
    _lock = _lockFor(_active!, e.position);
    final at = _point(e, size);
    switch (_active!) {
      case AnnotationTool.select:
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
        if (_grab(at)) return;
        widget.ink.setPage(widget.page, [
          ...widget.ink.on(widget.page),
          ...stampInk(
            _s.stamp,
            at,
            _s.pen.color,
            AnnotationSession.activeLayerId,
          ),
        ]);
        _pointer = null;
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
    final at = _point(e, size);
    if (_moveFrom case final from?) {
      setState(() => _moveBy = at - from);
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

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_stylus) _s.onStylusUp?.call();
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

  void _erase(Offset at) {
    const reach = 0.015;
    final items = widget.ink.on(widget.page);
    final kept = <InkItem>[];
    var changed = false;
    for (final i in items) {
      final left = layerVisible(i.layer) ? eraseFrom(i, at, reach) : [i];
      if (left.length != 1 || !identical(left.first, i)) changed = true;
      kept.addAll(left);
    }
    if (!changed) return;
    // One drag of the eraser is one undo step.
    widget.ink.setPage(widget.page, kept, join: _erasing);
    _erasing = true;
  }

  void _place(Offset at, String text, InkKind kind, double size) {
    final pen = _s.pen;
    widget.ink.add(
      widget.page,
      InkItem(
        kind: kind,
        layer: AnnotationSession.activeLayerId,
        color: pen.color,
        width: size,
        points: [at],
        text: text,
      ),
    );
  }

  Future<void> _addText(Offset at) async {
    final text = await askInkText(context);
    if (text == null || text.trim().isEmpty || !mounted) return;
    _place(at, text.trim(), InkKind.text, 22);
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
            if (selecting && _s.copiedInk != null) {
              _paste(_frac(e.localPosition, size));
              _s.update(() => _s.copiedInk = null);
              return;
            }
            _down(e, size);
          },
          onPointerMove: (e) => _move(e, size),
          onPointerUp: _up,
          onPointerCancel: _up,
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
            ],
          ),
        );
      },
    );
  }
}
