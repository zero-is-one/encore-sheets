import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Which edges a resize handle moves: -1 the left or top, 1 the right or
/// bottom, 0 neither.
typedef ZoneHandle = ({int x, int y});

/// One zone in the zone editor, a grey box over the music. Selected, it
/// can be resized by its corners and anywhere along its edges ([onResize]
/// with the handle and how far it moved, in pixels), and has a
/// green handle at the middle of its top edge to drag down and split it
/// ([onSplitMove] with how far below the top, [onSplitEnd] on release).
/// With [deleting] it shows Delete.
///
/// It's laid out [ZoneBox.reach] beyond the zone on every side, so the
/// handles can be grabbed from outside it too.
class ZoneBox extends StatelessWidget {
  const ZoneBox({
    required this.selected,
    required this.deleting,
    required this.onTap,
    required this.onResize,
    required this.onEditEnd,
    required this.onSplitMove,
    required this.onSplitEnd,
    required this.onDelete,
    this.splitAt,
    super.key,
  });

  final bool selected;
  final bool deleting;
  final VoidCallback onTap;
  final void Function(ZoneHandle handle, Offset delta) onResize;

  /// A resize ended.
  final VoidCallback onEditEnd;
  final ValueChanged<double> onSplitMove;
  final VoidCallback onSplitEnd;
  final VoidCallback onDelete;

  /// While splitting: the split line, in pixels below the zone's top.
  final double? splitAt;

  /// How far the box reaches past the zone for its handles.
  static const reach = 24.0;

  /// How far inside the zone its edges can be grabbed: at most this, and
  /// less in a small zone, so its middle can still be tapped.
  static const _inside = 16.0;

  /// Where a white square shows. The top edge has the split handle instead.
  static const _squares = <ZoneHandle>[
    (x: -1, y: -1),
    (x: 1, y: -1),
    (x: -1, y: 1),
    (x: 1, y: 1),
    (x: -1, y: 0),
    (x: 1, y: 0),
    (x: 0, y: 1),
  ];

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          left: reach,
          top: reach,
          right: reach,
          bottom: reach,
          child: _zone(context),
        ),
        if (selected) ...[
          Positioned.fill(child: _grips()),
          for (final h in _squares) _square(h),
          _splitHandle(context),
        ],
      ],
    );
  }

  Widget _zone(BuildContext context) {
    final split = splitAt;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected
              ? EncoreColors.amber.withValues(alpha: 0.14)
              : const Color(0x335A6070),
          border: Border.all(
            color: selected ? EncoreColors.amber : const Color(0xCC5A6070),
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Stack(
          children: [
            if (split != null)
              Positioned(
                left: 0,
                right: 0,
                top: split - 1,
                child: Container(height: 2, color: EncoreColors.emerald),
              ),
            if (deleting) Center(child: _deleteButton(context)),
          ],
        ),
      ),
    );
  }

  Widget _deleteButton(BuildContext context) => Tap(
    onTap: onDelete,
    radius: 10,
    color: EncoreColors.rose,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          const AppIcon(TablerIcons.trash, size: 15, color: Colors.white),
          Text(
            context.l10n.commonDelete,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );

  /// The corners and edges to drag, in a frame around the zone's middle.
  Widget _grips() => LayoutBuilder(
    builder: (context, box) {
      double grip(double side) =>
          reach + math.min(_inside, math.max(0, side - 2 * reach) / 4);
      final w = grip(box.maxWidth);
      final h = grip(box.maxHeight);
      return Stack(
        children: [
          for (final y in const [-1, 0, 1])
            for (final x in const [-1, 0, 1])
              if (x != 0 || y != 0)
                Positioned(
                  left: x > 0 ? null : (x < 0 ? 0 : w),
                  right: x < 0 ? null : (x > 0 ? 0 : w),
                  width: x == 0 ? null : w,
                  top: y > 0 ? null : (y < 0 ? 0 : h),
                  bottom: y < 0 ? null : (y > 0 ? 0 : h),
                  height: y == 0 ? null : h,
                  child: _grip((x: x, y: y)),
                ),
        ],
      );
    },
  );

  Widget _grip(ZoneHandle h) => MouseRegion(
    cursor: h.x == 0
        ? SystemMouseCursors.resizeUpDown
        : h.y == 0
        ? SystemMouseCursors.resizeLeftRight
        : h.x == h.y
        ? SystemMouseCursors.resizeUpLeftDownRight
        : SystemMouseCursors.resizeUpRightDownLeft,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      // From where the finger went down, so the edge stays under it.
      dragStartBehavior: DragStartBehavior.down,
      onPanUpdate: (d) => onResize(h, d.delta),
      onPanEnd: (_) => onEditEnd(),
    ),
  );

  /// A white square centred on its corner or side.
  Widget _square(ZoneHandle h) {
    const size = 18.0;
    const edge = reach - size / 2;
    // A side's square sits half-way along it.
    return Positioned(
      left: h.x > 0 ? null : (h.x < 0 ? edge : 0),
      right: h.x < 0 ? null : (h.x > 0 ? edge : 0),
      top: h.y > 0 ? null : (h.y < 0 ? edge : 0),
      bottom: h.y < 0 ? null : (h.y > 0 ? edge : 0),
      child: IgnorePointer(
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: EncoreColors.amber, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ),
    );
  }

  Widget _splitHandle(BuildContext context) {
    final label = context.l10n.reflowSplitHandle;
    return Positioned(
      top: reach - 14,
      left: 0,
      right: 0,
      child: Center(
        child: Semantics(
          label: label,
          child: Tooltip(
            message: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // The handle's middle is on the zone's top edge.
              onVerticalDragUpdate: (d) => onSplitMove(d.localPosition.dy - 14),
              onVerticalDragEnd: (_) => onSplitEnd(),
              child: Container(
                width: 44,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: EncoreColors.emerald,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const AppIcon(
                  TablerIcons.arrows_split,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
