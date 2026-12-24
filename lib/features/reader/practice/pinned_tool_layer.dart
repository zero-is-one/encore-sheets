import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/floating_card.dart';
import 'pinned_tool_card.dart';
import 'pinned_tools.dart';
import 'practice_tools.dart';

/// The pinned practice tools' cards ([PinnedTools]) over the page. Each is
/// dragged by any part of it; taps beside them reach the page. They keep
/// clear of the controls: [insets] from each edge.
class PinnedToolLayer extends StatefulWidget {
  const PinnedToolLayer({
    required this.tools,
    required this.notes,
    required this.insets,
    required this.onOpen,
    this.hidden,
    super.key,
  });

  final PracticeTools tools;

  /// What the Notes card shows: the open score's notes.
  final Widget notes;
  final EdgeInsets insets;

  /// Opens the whole tool (the Practice popover).
  final ValueChanged<PracticeTool> onOpen;

  /// Hides the card of this tool: the popover is showing it. Its spot is
  /// kept, so the other cards stay put.
  final PracticeTool? hidden;

  @override
  State<PinnedToolLayer> createState() => _PinnedToolLayerState();
}

class _PinnedToolLayerState extends State<PinnedToolLayer> {
  final _cards = {for (final t in PracticeTool.values) t: GlobalKey()};

  /// The card being dragged, and where its corner would be if nothing
  /// stopped it.
  PracticeTool? _dragged;
  Offset _at = Offset.zero;

  PinnedTools get _pinned => PinnedTools.shared;

  Offset _corner(PracticeTool tool) {
    final card = _cards[tool]!.currentContext!.findRenderObject()! as RenderBox;
    return card.localToGlobal(
      Offset.zero,
      ancestor: context.findRenderObject(),
    );
  }

  /// [corner] as parts of the room beside [tool]'s card.
  Offset _place(PracticeTool tool, Offset corner) {
    final all = context.size!;
    final card = _cards[tool]!.currentContext!.size!;
    double part(double at, double room) => room <= 0 ? 0 : at / room;
    return Offset(
      part(corner.dx, all.width - card.width),
      part(corner.dy, all.height - card.height),
    );
  }

  void _start(PracticeTool tool) {
    // One at a time: a second finger's card stays.
    if (_dragged != null && _pinned.has(_dragged!)) return;
    _dragged = tool;
    _at = _corner(tool);
    _pinned.startMoving(tool, {
      for (final t in _pinned.tools) t: _place(t, _corner(t)),
    });
  }

  void _drag(PracticeTool tool, Offset by) {
    if (_dragged != tool) return;
    _at += by;
    _pinned.moveTo(tool, _place(tool, _at));
  }

  void _end(PracticeTool tool) {
    if (_dragged == tool) _dragged = null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _pinned,
    builder: (context, _) => CustomMultiChildLayout(
      delegate: _Placing(
        tools: _pinned.tools,
        places: _pinned.places,
        insets: widget.insets,
        fromRight: Directionality.of(context) == TextDirection.ltr,
      ),
      children: [
        for (final tool in _pinned.tools)
          LayoutId(key: ValueKey(tool), id: tool, child: _card(tool)),
      ],
    ),
  );

  Widget _card(PracticeTool tool) => Visibility(
    visible: tool != widget.hidden,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: GestureDetector(
      key: _cards[tool],
      // What isn't a button on it doesn't reach the page either.
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      onPanStart: (_) => _start(tool),
      onPanUpdate: (d) => _drag(tool, d.delta),
      onPanEnd: (_) => _end(tool),
      onPanCancel: () => _end(tool),
      child: PinnedToolCard(
        tools: widget.tools,
        tool: tool,
        notes: widget.notes,
        onOpen: () => widget.onOpen(tool),
        onClose: () => _pinned.close(tool),
      ),
    ),
  );
}

/// Puts each card at its place, and the ones without a place one under
/// another down the page's end edge, in a new column when one is full,
/// around the cards already there.
class _Placing extends MultiChildLayoutDelegate {
  _Placing({
    required this.tools,
    required this.places,
    required this.insets,
    required this.fromRight,
  });

  final List<PracticeTool> tools;
  final Map<PracticeTool, Offset> places;
  final EdgeInsets insets;
  final bool fromRight;

  static const _gap = 8.0;

  @override
  void performLayout(Size size) {
    final room = BoxConstraints.loose(size).deflate(insets);
    final sizes = {for (final t in tools) t: layoutChild(t, room)};
    final taken = <Rect>[];
    void put(PracticeTool tool, Offset at) {
      positionChild(tool, at);
      taken.add(at & sizes[tool]!);
    }

    for (final t in tools) {
      if (places[t] case final place?) {
        put(t, FloatingCard.cornerFor(place, size, sizes[t]!, insets));
      }
    }
    for (final t in tools) {
      if (!places.containsKey(t)) {
        put(t, _freeSpot(size, sizes[t]!, taken));
      }
    }
  }

  Offset _freeSpot(Size size, Size card, List<Rect> taken) {
    final left = insets.left;
    final right = size.width - insets.right - card.width;
    final bottom = size.height - insets.bottom - card.height;
    // Against the edge, then beside each card, nearest the edge first.
    final columns = [
      if (fromRight) right else left,
      for (final r in taken)
        fromRight ? r.left - _gap - card.width : r.right + _gap,
    ]..sort((a, b) => fromRight ? b.compareTo(a) : a.compareTo(b));
    for (final x in columns) {
      if (x < left || x > right) continue;
      var y = insets.top;
      while (y <= bottom) {
        final spot = (Offset(x, y) & card).inflate(_gap - 0.1);
        final hit = taken.where(spot.overlaps);
        if (hit.isEmpty) return Offset(x, y);
        y = hit.map((r) => r.bottom).reduce(math.max) + _gap;
      }
    }
    // No room left: over the others, a little lower each time so every
    // card's top shows.
    return FloatingCard.cornerFor(
      Offset(fromRight ? 1 : 0, 0),
      size,
      card,
      insets.copyWith(
        top: math.max(
          insets.top,
          math.min(insets.top + 36.0 * taken.length, bottom),
        ),
      ),
    );
  }

  @override
  bool shouldRelayout(_Placing old) =>
      !listEquals(old.tools, tools) ||
      !mapEquals(old.places, places) ||
      old.insets != insets ||
      old.fromRight != fromRight;
}
