import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// A row of menu buttons you can slide across: press one and drag (finger,
/// pen or held mouse button) and each [DragOpenTarget] the pointer passes
/// over opens its menu, the way a desktop menu bar does. The press itself
/// is left to the buttons, which act on it.
class DragOpenGroup<T> extends StatefulWidget {
  const DragOpenGroup({
    required this.open,
    required this.onToggle,
    required this.child,
    super.key,
  });

  /// The menu open now, if any.
  final T? open;

  /// Opens [T]'s menu when it is shut, closes it when open (the buttons'
  /// own tap action). The group only calls it to open.
  final ValueChanged<T> onToggle;
  final Widget child;

  @override
  State<DragOpenGroup<T>> createState() => _DragOpenGroupState<T>();
}

class _DragOpenGroupState<T> extends State<DragOpenGroup<T>> {
  final _targets = <_DragOpenTargetState<T>>{};
  int? _pointer;
  Offset _down = Offset.zero;
  bool _dragging = false;

  /// What this drag last opened, so it isn't toggled shut again before
  /// the rebuild that marks it open arrives.
  T? _opened;

  void _onDown(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _down = event.position;
    _dragging = false;
    // The pressed button has already opened (or shut) its own menu.
    _opened = _targetAt(event.position);
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    if (!_dragging) {
      final slop = computeHitSlop(event.kind, null);
      if ((event.position - _down).distance <= slop) return;
      _dragging = true;
    }
    final value = _targetAt(event.position);
    if (value == null || value == widget.open || value == _opened) return;
    _opened = value;
    widget.onToggle(value);
  }

  void _onEnd(PointerEvent event) {
    if (event.pointer == _pointer) _pointer = null;
  }

  T? _targetAt(Offset global) {
    for (final target in _targets) {
      final box = target.context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      if ((Offset.zero & box.size).contains(box.globalToLocal(global))) {
        return target.widget.value;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _onDown,
    onPointerMove: _onMove,
    onPointerUp: _onEnd,
    onPointerCancel: _onEnd,
    child: widget.child,
  );
}

/// One button in a [DragOpenGroup]: sliding onto it opens [value]'s menu.
class DragOpenTarget<T> extends StatefulWidget {
  const DragOpenTarget({required this.value, required this.child, super.key});

  final T value;
  final Widget child;

  @override
  State<DragOpenTarget<T>> createState() => _DragOpenTargetState<T>();
}

class _DragOpenTargetState<T> extends State<DragOpenTarget<T>> {
  _DragOpenGroupState<T>? _group;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final group = context.findAncestorStateOfType<_DragOpenGroupState<T>>();
    if (group == _group) return;
    _group?._targets.remove(this);
    _group = group?.._targets.add(this);
  }

  @override
  void dispose() {
    _group?._targets.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
