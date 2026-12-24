import 'package:material_ui/material_ui.dart';

/// A small card over the page, dragged by any part of it that isn't a
/// button; taps beside it reach what's under it. It keeps clear of the
/// controls: [insets] from each edge.
class FloatingCard extends StatefulWidget {
  const FloatingCard({
    required this.place,
    required this.insets,
    required this.onMove,
    required this.child,
    this.onDropped,
    super.key,
  });

  /// Where it sits, as parts (0–1) of the room beside it; (0, 0) is the
  /// top left.
  final Offset place;
  final EdgeInsets insets;

  /// It's being dragged to here (not yet kept to 0–1).
  final ValueChanged<Offset> onMove;

  /// A drag ended.
  final VoidCallback? onDropped;
  final Widget child;

  /// Where the corner of a card of size [card] goes in [all]: at [place]
  /// (0–1 of the room beside it), then clear of [insets].
  static Offset cornerFor(
    Offset place,
    Size all,
    Size card,
    EdgeInsets insets,
  ) {
    double along(double at, double all, double card, double from, double to) {
      final last = all - card - to;
      // Too little room between the controls: under the top ones.
      return last < from ? from : (at * (all - card)).clamp(from, last);
    }

    return Offset(
      along(place.dx, all.width, card.width, insets.left, insets.right),
      along(place.dy, all.height, card.height, insets.top, insets.bottom),
    );
  }

  @override
  State<FloatingCard> createState() => _FloatingCardState();
}

class _FloatingCardState extends State<FloatingCard> {
  final _card = GlobalKey();

  /// Where the card's corner is while it's dragged.
  Offset? _at;

  /// The room the card can move in: all of it less the card.
  Size get _room {
    final all = context.size!;
    final card = _card.currentContext!.size!;
    return Size(all.width - card.width, all.height - card.height);
  }

  void _start(DragStartDetails _) {
    final card = _card.currentContext!.findRenderObject()! as RenderBox;
    _at = card.localToGlobal(Offset.zero, ancestor: context.findRenderObject());
  }

  void _drag(DragUpdateDetails d) {
    final at = _at;
    if (at == null) return;
    final moved = _at = at + d.delta;
    final room = _room;
    if (room.width <= 0 || room.height <= 0) return;
    widget.onMove(Offset(moved.dx / room.width, moved.dy / room.height));
  }

  @override
  Widget build(BuildContext context) => CustomSingleChildLayout(
    delegate: _Placing(widget.place, widget.insets),
    child: GestureDetector(
      key: _card,
      // What isn't a button on it doesn't reach the page either.
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      onPanStart: _start,
      onPanUpdate: _drag,
      onPanEnd: (_) {
        _at = null;
        widget.onDropped?.call();
      },
      onPanCancel: () => _at = null,
      child: widget.child,
    ),
  );
}

/// Puts the card at [FloatingCard.cornerFor].
class _Placing extends SingleChildLayoutDelegate {
  const _Placing(this.place, this.insets);

  final Offset place;
  final EdgeInsets insets;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(insets);

  @override
  Offset getPositionForChild(Size size, Size child) =>
      FloatingCard.cornerFor(place, size, child, insets);

  @override
  bool shouldRelayout(_Placing old) =>
      old.place != place || old.insets != insets;
}
