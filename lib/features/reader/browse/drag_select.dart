import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Selecting list rows by dragging over them in select mode, or after
/// holding one, which starts it. The row the
/// drag starts on is turned on or off, and every row between it and the
/// pointer follows; going back gives rows passed by mistake what they had.
/// Held near an end of the list, it scrolls on. The rows are
/// [DragSelectRow]s.
class DragSelect<T> {
  DragSelect({
    required this.order,
    required this.selected,
    required this.onStart,
    required this.onChange,
  });

  /// The ids of the rows listed now, top to bottom.
  final List<T> Function() order;

  /// The selected ids; null out of select mode, which ends a drag.
  final Set<T>? Function() selected;

  /// A row was held outside select mode: starts it, with nothing selected.
  final VoidCallback onStart;
  final ValueChanged<Set<T>> onChange;

  final _rows = <_DragSelectRowState<T>>{};

  T? _from;

  /// What was selected when the drag started, and as it last left it.
  Set<T> _before = {};
  Set<T> _written = {};
  bool _adding = true;
  T? _last;

  Offset _start = Offset.zero;

  /// The pointer went somewhere: a finger holding a row is never quite
  /// still, and starting select mode can move the rows under it.
  bool _moved = false;
  Offset _pointer = Offset.zero;
  ScrollableState? _scrollable;
  EdgeDraggingAutoScroller? _scroller;

  /// How near an end of the list the pointer scrolls it: at the bottom,
  /// from over the bar of actions.
  static const _topEdge = 40.0;
  static const _bottomEdge = 76.0;

  /// False while another finger is already dragging.
  bool _begin(_DragSelectRowState<T> row, Offset pointer) {
    if (_from != null) return false;
    if (this.selected() == null) onStart();
    final selected = this.selected();
    if (selected == null) return false;
    final id = row.widget.id;
    _from = id;
    _last = null;
    _before = {...selected};
    _written = _before;
    _adding = !selected.contains(id);
    _start = _pointer = pointer;
    _moved = false;
    final scrollable = _scrollable = Scrollable.of(row.context);
    _scroller = EdgeDraggingAutoScroller(
      scrollable,
      onScrollViewScrolled: () {
        // What it scrolls to moves with the list; the pointer doesn't.
        _scroll();
        // Once the rows are laid out where they scrolled to.
        WidgetsBinding.instance.addPostFrameCallback((_) => _aim());
      },
      velocityScalar: 30,
    );
    _reach(id);
    return true;
  }

  void _move(Offset pointer) {
    if (_from == null) return;
    _moved = _moved || (pointer - _start).distance > 8;
    if (!_moved) return;
    _pointer = pointer;
    _aim();
    _scroll();
  }

  /// Scrolls on while the pointer is near an end of the list.
  void _scroll() {
    final view = _viewport;
    if (_from == null || view == null) return;
    final pointer = _pointer;
    // Only the way the drag goes, so one that starts near an end doesn't
    // scroll at once.
    final target = Rect.fromLTRB(
      pointer.dx,
      pointer.dy - (pointer.dy < _start.dy ? _topEdge : 0),
      pointer.dx,
      pointer.dy + (pointer.dy > _start.dy ? _bottomEdge : 0),
    );
    if (target.height < view.height) {
      _scroller?.startAutoScrollIfNecessary(target);
    }
  }

  void _end() {
    _scroller?.stopAutoScroll();
    _scroller = null;
    _scrollable = null;
    _from = null;
    _last = null;
  }

  Rect? get _viewport {
    final scrollable = _scrollable;
    if (scrollable == null || !scrollable.mounted) return null;
    final box = scrollable.context.findRenderObject();
    return box is RenderBox && box.hasSize ? _onScreen(box) : null;
  }

  /// Where [box] is on the screen; null for a row kept alive out of the
  /// list, which is nowhere.
  static Rect? _onScreen(RenderBox box) {
    final transform = box.getTransformTo(null);
    if (transform.determinant() == 0) return null;
    return MatrixUtils.transformRect(transform, Offset.zero & box.size);
  }

  /// Takes the selection to the row nearest the pointer.
  void _aim() {
    final view = _viewport;
    if (_from == null || view == null) return;
    final y = clampDouble(_pointer.dy, view.top, view.bottom);
    T? nearest;
    var least = double.infinity;
    for (final row in _rows) {
      final box = row.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final at = _onScreen(box);
      if (at == null) continue;
      final away = (y - clampDouble(y, at.top, at.bottom)).abs();
      if (away < least) (nearest, least) = (row.widget.id, away);
    }
    if (nearest != null) _reach(nearest);
  }

  void _reach(T id) {
    if (id == _last) return;
    // Changed by something else meanwhile (a sync, Cancel): let go.
    final selected = this.selected();
    if (selected == null || !setEquals(selected, _written)) return _end();
    final ids = order();
    final (a, b) = (ids.indexOf(_from as T), ids.indexOf(id));
    if (a < 0 || b < 0) return;
    _last = id;
    final passed = ids.sublist(a < b ? a : b, (a < b ? b : a) + 1);
    final next = {..._before};
    _adding ? next.addAll(passed) : next.removeAll(passed);
    if (setEquals(next, _written)) return;
    _written = {...next};
    onChange(next);
  }
}

/// A list row that [DragSelect] selects by dragging: from anywhere after
/// holding it, in select mode or not. In select mode also at once, with a
/// mouse from anywhere on it, by touch down its checkbox (elsewhere that
/// scrolls).
class DragSelectRow<T> extends StatefulWidget {
  const DragSelectRow({
    required this.drag,
    required this.id,
    required this.child,
    this.start = 0,
    this.checkWidth = 48,
    super.key,
  });

  final DragSelect<T> drag;
  final T id;

  /// Left alone at the row's start: the grip that reorders it.
  final double start;

  /// How wide the checkbox's part of the row is, from [start].
  final double checkWidth;
  final Widget child;

  @override
  State<DragSelectRow<T>> createState() => _DragSelectRowState<T>();
}

/// Kept alive while dragging, so scrolling the row away doesn't end it.
class _DragSelectRowState<T> extends State<DragSelectRow<T>>
    with AutomaticKeepAliveClientMixin {
  bool _dragging = false;

  @override
  bool get wantKeepAlive => _dragging;

  @override
  void initState() {
    super.initState();
    widget.drag._rows.add(this);
  }

  @override
  void dispose() {
    widget.drag._rows.remove(this);
    if (_dragging) widget.drag._end();
    super.dispose();
  }

  void _begin(Offset pointer) {
    _dragging = widget.drag._begin(this, pointer);
    updateKeepAlive();
  }

  void _move(Offset pointer) {
    if (_dragging) widget.drag._move(pointer);
  }

  void _end() {
    if (!_dragging) return;
    _dragging = false;
    widget.drag._end();
    updateKeepAlive();
  }

  /// How far [event] is from the row's start, past what's left alone.
  double _along(PointerDownEvent event) {
    final x = event.localPosition.dx;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return (rtl ? context.size!.width - x : x) - widget.start;
  }

  bool _drags(PointerDownEvent event) {
    if (widget.drag.selected() == null) return false;
    final x = _along(event);
    return x >= 0 &&
        (event.kind == PointerDeviceKind.mouse || x < widget.checkWidth);
  }

  bool _holds(PointerDownEvent event) => _along(event) >= 0;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        _RowDrag: GestureRecognizerFactoryWithHandlers<_RowDrag>(
          () => _RowDrag(_drags),
          (r) => r
            ..onStart = ((d) => _begin(d.globalPosition))
            ..onUpdate = ((d) => _move(d.globalPosition))
            ..onEnd = ((_) => _end())
            ..onCancel = _end,
        ),
        _RowHold: GestureRecognizerFactoryWithHandlers<_RowHold>(
          () => _RowHold(_holds),
          (r) => r
            ..onLongPressStart = (d) {
              Feedback.forLongPress(context);
              _begin(d.globalPosition);
            }
            ..onLongPressMoveUpdate = ((d) => _move(d.globalPosition))
            ..onLongPressEnd = ((_) => _end())
            ..onLongPressCancel = _end,
        ),
      },
      child: widget.child,
    );
  }
}

/// Starts only where [allowed] says, leaving the rest to scrolling.
class _RowDrag extends VerticalDragGestureRecognizer {
  _RowDrag(this.allowed);

  final bool Function(PointerDownEvent event) allowed;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      event is PointerDownEvent &&
      allowed(event) &&
      super.isPointerAllowed(event);
}

class _RowHold extends LongPressGestureRecognizer {
  _RowHold(this.allowed);

  final bool Function(PointerDownEvent event) allowed;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      allowed(event) && super.isPointerAllowed(event);
}
