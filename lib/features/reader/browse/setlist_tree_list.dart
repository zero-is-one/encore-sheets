import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'setlist_tree.dart';

/// The Setlists list as a tree: [rows], each [row] indented under its
/// folder, as a sliver of rows all as tall as [prototype]. With [onDrop],
/// each has dots to drag it by: between two rows, into a folder, or out of
/// one.
class SetlistTreeList extends StatefulWidget {
  const SetlistTreeList({
    required this.rows,
    required this.prototype,
    required this.row,
    this.onDrop,
    this.onHoverOpen,
    super.key,
  });

  final List<SetlistTreeRow> rows;
  final Widget prototype;

  /// The row for a folder or setlist; `target` when a dragged one would go
  /// into it.
  final Widget Function(SetlistNode node, {required bool target}) row;

  /// `dragged` was let go at `drop`, a place in [rows].
  final void Function(SetlistNode dragged, TreeDrop drop)? onDrop;

  /// A dragged row was held over a folder for a moment.
  final ValueChanged<SetlistFolder>? onHoverOpen;

  /// How far in each folder puts what's in it, and from how many folders
  /// in it stops adding up (names need the room).
  static const indent = 22.0;
  static const maxIndents = 6;

  static const _gap = 2.0;

  /// How long to hold over a closed folder before it opens.
  static const hoverOpen = Duration(milliseconds: 700);

  @override
  State<SetlistTreeList> createState() => _SetlistTreeListState();
}

class _SetlistTreeListState extends State<SetlistTreeList> {
  final _sliver = GlobalKey();

  SetlistNode? _dragged;
  Offset? _pointer;
  TreeDrop? _drop;
  EdgeDraggingAutoScroller? _scroller;

  /// The folder the pointer is holding over, and the wait to open it.
  Timer? _hover;
  String? _hovered;

  @override
  void dispose() {
    _hover?.cancel();
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  /// The list changed under the drag (a folder opened): look again once
  /// it's laid out. Until then the old place means another row.
  @override
  void didUpdateWidget(SetlistTreeList old) {
    super.didUpdateWidget(old);
    if (_dragged == null) return;
    _drop = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _aim();
    });
  }

  void _start(SetlistNode node) {
    _scroller = EdgeDraggingAutoScroller(
      Scrollable.of(context),
      onScrollViewScrolled: _aim,
      velocityScalar: 30,
    );
    setState(() => _dragged = node);
  }

  void _move(Offset pointer) {
    _pointer = pointer;
    _scroller?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: pointer, width: 1, height: 56),
    );
    _aim();
  }

  void _end() {
    final (dragged, drop) = (_dragged, _drop);
    _scroller?.stopAutoScroll();
    _hover?.cancel();
    _hovered = null;
    setState(() {
      _dragged = null;
      _pointer = null;
      _drop = null;
    });
    if (dragged != null && drop != null) widget.onDrop?.call(dragged, drop);
  }

  /// Finds where the pointer would drop the row now. All rows are as tall
  /// as each other, so one that is laid out places them all.
  void _aim() {
    final (dragged, pointer) = (_dragged, _pointer);
    if (dragged == null || pointer == null) return;
    final sliver = _sliver.currentContext?.findRenderObject();
    if (sliver is! RenderSliverMultiBoxAdaptor) return;
    final first = sliver.firstChild;
    if (first == null) return;
    final at = first.globalToLocal(pointer);
    // Let go well beside the list: it stays where it was.
    final beside = at.dx < -60 || at.dx > first.size.width + 60;
    final drop = beside
        ? null
        : treeDropAt(
            widget.rows,
            dragged,
            sliver.indexOf(first) + at.dy / first.size.height,
          );
    _hoverOver(drop);
    if (drop != _drop) setState(() => _drop = drop);
  }

  void _hoverOver(TreeDrop? drop) {
    final folder = drop?.edge == DropEdge.into
        ? widget.rows[drop!.row].node as SetlistFolder
        : null;
    if (folder?.path == _hovered) return;
    _hover?.cancel();
    _hovered = folder?.path;
    if (folder == null) return;
    _hover = Timer(SetlistTreeList.hoverOpen, () {
      if (mounted) widget.onHoverOpen?.call(folder);
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    if (rows.isEmpty) return const SliverToBoxAdapter();
    return SliverPrototypeExtentList.builder(
      key: _sliver,
      itemCount: rows.length,
      prototypeItem: Padding(
        padding: const EdgeInsets.only(bottom: SetlistTreeList._gap),
        child: widget.prototype,
      ),
      findChildIndexCallback: (key) {
        final i = rows.indexWhere((r) => ValueKey(r.node.key) == key);
        return i < 0 ? null : i;
      },
      itemBuilder: (context, i) => _item(i),
    );
  }

  Widget _item(int i) {
    final (:node, :depth) = widget.rows[i];
    final drop = _drop;
    final end = drop != null && drop.row == widget.rows.length;
    final edge = drop?.row == i
        ? drop!.edge
        // Under the last row: the end of the top level.
        : end && i == widget.rows.length - 1
        ? DropEdge.after
        : null;
    return Stack(
      key: ValueKey(node.key),
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: SetlistTreeList._gap),
          child: Opacity(
            opacity: _dragged?.key == node.key ? 0.35 : 1,
            child: Row(
              children: [
                for (var d = 0; d < _indents(depth); d++) const _Guide(),
                Expanded(
                  child: widget.row(node, target: edge == DropEdge.into),
                ),
                if (widget.onDrop != null)
                  _Grip(
                    node: node,
                    onStart: () => _start(node),
                    onMove: _move,
                    onEnd: _end,
                    onCancel: () => _drop = null,
                  ),
              ],
            ),
          ),
        ),
        if (edge != null && edge != DropEdge.into)
          PositionedDirectional(
            start: _indents(end ? 0 : depth) * SetlistTreeList.indent,
            end: 0,
            top: edge == DropEdge.before ? 0 : null,
            bottom: edge == DropEdge.after ? 0 : null,
            height: 2,
            child: const IgnorePointer(
              child: ColoredBox(color: EncoreColors.amber),
            ),
          ),
      ],
    );
  }

  static int _indents(int depth) => math.min(depth, SetlistTreeList.maxIndents);
}

/// One step in, with a line down from the folder it's in.
class _Guide extends StatelessWidget {
  const _Guide();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: SetlistTreeList.indent,
    height: 40,
    child: Center(
      child: SizedBox(
        width: 1,
        height: 40,
        child: ColoredBox(color: EncoreColors.fillStrong),
      ),
    ),
  );
}

/// The dots that drag [node]'s row. Kept alive while dragging, so
/// scrolling the row away doesn't drop it.
class _Grip extends StatefulWidget {
  const _Grip({
    required this.node,
    required this.onStart,
    required this.onMove,
    required this.onEnd,
    required this.onCancel,
  });

  final SetlistNode node;
  final VoidCallback onStart;
  final ValueChanged<Offset> onMove;
  final VoidCallback onEnd;

  /// The touch was taken away, not let go ([onEnd] follows).
  final VoidCallback onCancel;

  @override
  State<_Grip> createState() => _GripState();
}

class _GripState extends State<_Grip> with AutomaticKeepAliveClientMixin {
  bool _dragging = false;

  @override
  bool get wantKeepAlive => _dragging;

  void _setDragging(bool on) {
    _dragging = on;
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Listener(
      onPointerCancel: (_) => widget.onCancel(),
      child: Draggable<SetlistNode>(
        data: widget.node,
        maxSimultaneousDrags: 1,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () {
          _setDragging(true);
          widget.onStart();
        },
        onDragUpdate: (d) => widget.onMove(d.globalPosition),
        onDragEnd: (_) {
          _setDragging(false);
          widget.onEnd();
        },
        feedback: _DragPill(
          node: widget.node,
          rtl: Directionality.of(context) == TextDirection.rtl,
        ),
        child: Semantics(
          label: context.l10n.setlistDragToReorder,
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: ColoredBox(
              // Takes presses between the dots too.
              color: Colors.transparent,
              child: SizedBox(
                width: 36,
                height: 44,
                child: Center(
                  child: AppIcon(
                    TablerIcons.grip_vertical,
                    size: 15,
                    color: EncoreColors.iconFaint,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The dragged row's name, beside the pointer (toward the list).
class _DragPill extends StatelessWidget {
  const _DragPill({required this.node, required this.rtl});

  final SetlistNode node;
  final bool rtl;

  @override
  Widget build(BuildContext context) => FractionalTranslation(
    translation: Offset(rtl ? 0 : -1, -0.5),
    child: Material(
      type: MaterialType.transparency,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: EncoreColors.ink,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: EncoreColors.amber),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            AppIcon(
              node is SetlistFolder ? TablerIcons.folder : TablerIcons.playlist,
              size: 15,
              color: node is SetlistFolder
                  ? EncoreColors.textSecondary
                  : EncoreColors.setlist,
            ),
            Flexible(
              child: Text(
                node.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
