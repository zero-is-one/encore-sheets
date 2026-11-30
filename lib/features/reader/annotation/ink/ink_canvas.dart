import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/app_prefs.dart';
import '../annotation_session.dart';
import 'ink_model.dart';
import 'ink_painter.dart';
import 'ink_shapes.dart';
import 'ink_text_dialog.dart';

part 'ink_canvas_select.dart';

/// Laid over page [page] while marking up with an ink tool: draws with the
/// pen or highlighter (straight with the ruler), rubs out whole strokes
/// with the eraser, drags out shapes, places stamps and text, and boxes ink
/// with Select › Ink. Stylus pressure varies the width. With a stylus in
/// use and "Finger draws" off, fingers are ignored.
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
  int? _pointer;
  bool _stylus = false;

  /// Select › Ink: dragging the selection moves it by this much.
  Offset? _moveFrom;
  Offset _moveBy = Offset.zero;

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

  void _down(PointerDownEvent e, Size size) {
    if (_pointer != null || !_accepts(e)) return;
    _pointer = e.pointer;
    _stylus = e.kind == PointerDeviceKind.stylus;
    if (_stylus) _s.onStylusDown?.call();
    _active = _toolFor(e);
    final at = _frac(e.localPosition, size);
    switch (_active!) {
      case AnnotationTool.select:
        final sel = _s.inkSelection;
        if (_s.inkPage == widget.page &&
            sel.isNotEmpty &&
            _selectionBounds().inflate(0.02).contains(at)) {
          _moveFrom = at;
          return;
        }
        _s.update(() => _s.inkSelection = {});
      case AnnotationTool.stamps:
        _place(at, _s.stamp, InkKind.stamp, 30);
        _pointer = null;
        return;
      case AnnotationTool.text:
        _pointer = null;
        _addText(at);
        return;
      default:
    }
    setState(() {
      _points
        ..clear()
        ..add(at);
      _pressures
        ..clear()
        ..add(_pressure(e));
    });
  }

  double _pressure(PointerEvent e) {
    if (!_stylus || !StylusPrefs.shared.pressure) return 0.5;
    final range = e.pressureMax - e.pressureMin;
    return range <= 0
        ? 0.5
        : ((e.pressure - e.pressureMin) / range).clamp(0, 1);
  }

  void _move(PointerMoveEvent e, Size size) {
    if (e.pointer != _pointer) return;
    final at = _frac(e.localPosition, size);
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
      _pressures.add(_pressure(e));
    });
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_stylus) _s.onStylusUp?.call();
    if (_moveFrom != null) {
      _commitMove();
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
    });
  }

  /// The stroke being drawn, as it would be saved.
  InkItem? _current() {
    if (_points.isEmpty) return null;
    final tool = _active;
    final layer = AnnotationSession.activeLayerId;
    final pen = _s.pen;
    switch (tool) {
      case AnnotationTool.pencil || AnnotationTool.highlighter:
        final marker = tool == AnnotationTool.highlighter;
        final p = marker ? _s.marker : pen;
        // The ruler draws a straight line from where the stroke began.
        final straight = _s.ruler && _points.length > 1;
        final pts = straight ? [_points.first, _points.last] : [..._points];
        return InkItem(
          kind: marker ? InkKind.highlighter : InkKind.pen,
          layer: layer,
          color: p.color,
          width: p.width,
          opacity: p.opacity,
          points: pts,
          pressures: _stylus && !straight ? [..._pressures] : const [],
        );
      case AnnotationTool.shapes:
        if (_points.length < 2) return null;
        return InkItem(
          kind: InkKind.pen,
          layer: layer,
          color: pen.color,
          width: pen.width,
          opacity: pen.opacity,
          points: shapePoints(_s.shape, _points.first, _points.last),
        );
      default:
        return null;
    }
  }

  void _erase(Offset at) {
    const reach = 0.015;
    final items = widget.ink.on(widget.page);
    final kept = [
      for (final i in items)
        if (!layerVisible(i.layer) || !inkTouches(i, at, reach)) i,
    ];
    if (kept.length != items.length) widget.ink.setPage(widget.page, kept);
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
