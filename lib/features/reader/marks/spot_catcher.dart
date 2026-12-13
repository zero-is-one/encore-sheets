import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Under one page's marks while the Buttons editor is open: a tap (or a
/// right-click) on an empty spot is reported to [onSpot] in page
/// fractions. Marks sit above it and take their own taps. A finger or
/// mouse that moves is swiping or panning the page, and a second finger is
/// zooming it: neither is a tap.
class SpotCatcher extends StatefulWidget {
  const SpotCatcher({required this.onSpot, super.key});

  final ValueChanged<Offset> onSpot;

  @override
  State<SpotCatcher> createState() => _SpotCatcherState();
}

class _SpotCatcherState extends State<SpotCatcher> {
  final _down = <int>{};
  int? _finger;
  bool _cancelled = false;
  Offset _start = Offset.zero;

  void _pointerDown(PointerDownEvent e) {
    _down.add(e.pointer);
    if (_down.length > 1) {
      _cancelled = true;
      return;
    }
    _finger = e.pointer;
    _cancelled = false;
    _start = e.position;
  }

  void _pointerMove(PointerMoveEvent e) {
    if (e.pointer != _finger || _cancelled) return;
    if ((e.position - _start).distance > kTouchSlop) _cancelled = true;
  }

  void _pointerUp(PointerUpEvent e) {
    _down.remove(e.pointer);
    if (e.pointer != _finger) return;
    _finger = null;
    if (_cancelled) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final local = box.globalToLocal(e.position);
    widget.onSpot(
      Offset(
        (local.dx / box.size.width).clamp(0.02, 0.98),
        (local.dy / box.size.height).clamp(0.02, 0.98),
      ),
    );
  }

  void _pointerCancel(PointerCancelEvent e) {
    _down.remove(e.pointer);
    if (e.pointer == _finger) _finger = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _pointerDown,
    onPointerMove: _pointerMove,
    onPointerUp: _pointerUp,
    onPointerCancel: _pointerCancel,
    child: const SizedBox.expand(),
  );
}
