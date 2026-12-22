import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../face/face_settings.dart';
import '../../face/ui/face_on_dot.dart';
import 'reader_tools.dart';

/// The pinned tools at the top of the Tools menu, each an icon over its
/// name, in rows of [pinnedToolsPerRow]. Tap one to open it. Hold one to
/// pick it up and drag it: the others slide aside as it passes over them,
/// and letting go among the pins keeps the new order. Letting go anywhere
/// else puts it back, except on the menu's [PinTrash], which unpins it.
/// [onDragging] reports when a drag starts and ends, so the menu can show
/// the trash. Alt+arrow keys and screen-reader actions move a pin too.
/// While [editing] (the menu's Edit pins), a pin drags without the hold,
/// shows a grip, and has a ✕ that unpins it; tapping it opens nothing.
class PinnedToolsGrid extends StatefulWidget {
  const PinnedToolsGrid({
    required this.pins,
    required this.onOpen,
    required this.onDragging,
    this.editing = false,
    super.key,
  });

  static const tileHeight = 60.0;
  static const gap = 6.0;

  final List<ReaderTool> pins;
  final ValueChanged<ReaderTool> onOpen;
  final ValueChanged<bool> onDragging;
  final bool editing;

  @override
  State<PinnedToolsGrid> createState() => _PinnedToolsGridState();
}

class _PinnedToolsGridState extends State<PinnedToolsGrid> {
  /// The order shown while a tile is dragged over the others.
  List<ReaderTool>? _preview;
  ReaderTool? _dragged;

  List<ReaderTool> get _order => _preview ?? widget.pins;

  /// The dragged tile is over [over]: it takes [over]'s place.
  void _hover(ReaderTool over) {
    final d = _dragged;
    if (d == null || d == over) return;
    final to = _order.indexOf(over);
    if (to < 0) return;
    setState(() => _preview = movedPin(_order, d, to));
  }

  /// Dropped among the pins: the order shown is the order kept.
  void _drop() {
    final p = _preview;
    if (p != null) reorderPins(p);
  }

  void _start(ReaderTool t) {
    setState(() => _dragged = t);
    widget.onDragging(true);
  }

  void _end() {
    setState(() {
      _dragged = null;
      _preview = null;
    });
    widget.onDragging(false);
  }

  @override
  Widget build(BuildContext context) {
    const h = PinnedToolsGrid.tileHeight;
    const gap = PinnedToolsGrid.gap;
    const perRow = pinnedToolsPerRow;
    final order = _order;
    final rows = (order.length + perRow - 1) ~/ perRow;
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - gap * (perRow - 1)) / perRow;
        // Leaving the pins (for the trash, or anywhere else) puts the
        // others back as they were.
        return DragTarget<ReaderTool>(
          onWillAcceptWithDetails: (d) => d.data == _dragged,
          onAcceptWithDetails: (_) => _drop(),
          onLeave: (_) {
            if (_preview != null) setState(() => _preview = null);
          },
          builder: (context, _, _) => SizedBox(
            height: rows * h + (rows - 1) * gap,
            child: Stack(
              children: [
                for (var i = 0; i < order.length; i++)
                  AnimatedPositionedDirectional(
                    key: ValueKey(order[i]),
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    start: (i % perRow) * (w + gap),
                    top: (i ~/ perRow) * (h + gap),
                    width: w,
                    height: h,
                    child: _tile(context, order[i], i, w),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tile(BuildContext context, ReaderTool t, int i, double w) {
    final l10n = context.l10n;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Left and right on screen: in right-to-left languages left is later.
    final left = rtl ? i + 1 : i - 1;
    final right = rtl ? i - 1 : i + 1;
    final last = widget.pins.length - 1;
    void moveTo(int to) {
      if (to >= 0 && to <= last) reorderPins(movedPin(widget.pins, t, to));
    }

    final editing = widget.editing;
    final face = _PinFace(tool: t, label: t.label(l10n), grip: editing);
    final feedback = _Lifted(width: w, child: face);
    final gone = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EncoreColors.fillStrong),
      ),
    );
    Widget draggable(Widget child) => editing
        // Editing: a drag moves it at once; a tap still reaches its ✕.
        ? Draggable<ReaderTool>(
            data: t,
            onDragStarted: () => _start(t),
            onDragEnd: (_) => _end(),
            feedback: feedback,
            childWhenDragging: gone,
            child: child,
          )
        : LongPressDraggable<ReaderTool>(
            data: t,
            delay: const Duration(milliseconds: 300),
            onDragStarted: () => _start(t),
            onDragEnd: (_) => _end(),
            feedback: feedback,
            childWhenDragging: gone,
            child: child,
          );
    return DragTarget<ReaderTool>(
      onWillAcceptWithDetails: (d) => d.data == _dragged,
      onMove: (_) => _hover(t),
      onAcceptWithDetails: (_) => _drop(),
      builder: (context, _, _) => draggable(
        Semantics(
          customSemanticsActions: {
            if (left >= 0 && left <= last)
              CustomSemanticsAction(label: l10n.toolsPinMoveLeft): () =>
                  moveTo(left),
            if (right >= 0 && right <= last)
              CustomSemanticsAction(label: l10n.toolsPinMoveRight): () =>
                  moveTo(right),
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(
                LogicalKeyboardKey.arrowLeft,
                alt: true,
              ): () =>
                  moveTo(left),
              const SingleActivator(
                LogicalKeyboardKey.arrowRight,
                alt: true,
              ): () =>
                  moveTo(right),
            },
            child: Stack(
              children: [
                Positioned.fill(
                  child: Tap(
                    onTap: editing ? null : () => widget.onOpen(t),
                    radius: 10,
                    color: EncoreColors.fillRaised,
                    border: editing
                        ? Border.all(color: EncoreColors.border)
                        : null,
                    child: face,
                  ),
                ),
                if (editing)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: _Unpin(
                      label: l10n.toolsUnpinTool(t.label(l10n)),
                      onTap: () => togglePin(t),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A pin's ✕ while editing: unpins it.
class _Unpin extends StatelessWidget {
  const _Unpin({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 14,
    minHit: 0,
    tooltip: label,
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: EncoreColors.fillStrong,
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: AppIcon(TablerIcons.x, size: 11, color: Colors.white),
        ),
      ),
    ),
  );
}

/// A pinned tool's icon with its name under it.
class _PinFace extends StatelessWidget {
  const _PinFace({required this.tool, required this.label, this.grip = false});

  final ReaderTool tool;
  final String label;

  /// Editing pins: a grip at the start says it can be dragged.
  final bool grip;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (grip)
        PositionedDirectional(
          start: 4,
          top: 0,
          bottom: 0,
          child: Center(
            child: AppIcon(
              TablerIcons.grip_vertical,
              size: 12,
              color: EncoreColors.iconFaint,
            ),
          ),
        ),
      Positioned.fill(child: _face()),
    ],
  );

  Widget _face() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            AppIcon(
              tool.locked ? TablerIcons.lock : tool.icon,
              size: 18,
              color: Colors.white,
            ),
            if (tool == ReaderTool.faceGestures && FaceSettings.shared.on)
              const PositionedDirectional(top: -2, end: -6, child: FaceOnDot()),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: EncoreText.sans(
            size: TextSize.caption,
            color: EncoreColors.textPrimary,
          ),
        ),
      ],
    ),
  );
}

/// The tile under the finger while it's dragged: a little larger, with a
/// shadow, so it reads as picked up.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scale: 1.08,
    child: Container(
      width: width,
      height: PinnedToolsGrid.tileHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF2A2B31),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EncoreColors.fillStrong),
        boxShadow: const [
          BoxShadow(
            color: Color(0x88000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}

/// Over the tools below the pins while a pin is dragged, filling the space
/// it is given: drop the pin here to unpin it. It turns rose while a pin
/// is over it.
class PinTrash extends StatelessWidget {
  const PinTrash({super.key});

  @override
  Widget build(BuildContext context) => DragTarget<ReaderTool>(
    onWillAcceptWithDetails: (d) => pinnedTools.value.contains(d.data),
    onAcceptWithDetails: (d) => togglePin(d.data),
    builder: (context, candidates, _) {
      final over = candidates.isNotEmpty;
      final color = over ? EncoreColors.rose : EncoreColors.textTertiary;
      return AnimatedScale(
        scale: over ? 1.02 : 1,
        duration: const Duration(milliseconds: 120),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // Opaque: it hides the tools underneath.
            color: over
                ? Color.alphaBlend(
                    EncoreColors.rose.withValues(alpha: 0.18),
                    EncoreColors.ink,
                  )
                : EncoreColors.ink,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: over ? EncoreColors.rose : EncoreColors.iconFaint,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(TablerIcons.trash, size: 28, color: color),
              const SizedBox(height: 10),
              Text(
                context.l10n.toolsUnpin,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
