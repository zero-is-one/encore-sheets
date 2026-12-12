import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../page_editor_model.dart';
import 'page_thumb.dart';

/// Height of the position number under each page.
const pageTileLabelHeight = 30.0;

/// One page in the grid: tap to select, long-press (or mouse-hold) and drag
/// onto another position to move it. While a page is dragged over this
/// tile, [onHover] reports whether the pointer is past its middle.
class PageTile extends StatelessWidget {
  const PageTile({
    required this.entry,
    required this.position,
    required this.selected,
    required this.thumb,
    required this.width,
    this.aspectOf,
    required this.onTap,
    required this.onHover,
    required this.onDrop,
    required this.onDragEnd,
    this.barLeft = false,
    this.barRight = false,
    super.key,
  });

  final PageEntry entry;

  /// 1-based position shown under the page.
  final int position;
  final bool selected;
  final PageThumbBuilder thumb;
  final PageAspectOf? aspectOf;

  /// Tile width, for the drag feedback.
  final double width;
  final VoidCallback onTap;
  final ValueChanged<bool> onHover;
  final ValueChanged<int> onDrop;
  final VoidCallback onDragEnd;

  /// Amber insertion bar before / after this page.
  final bool barLeft;
  final bool barRight;

  @override
  Widget build(BuildContext context) {
    final page = _page();
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => true,
      onMove: (d) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null) return;
        final local = box.globalToLocal(d.offset);
        onHover(local.dx > box.size.width / 2);
      },
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, candidates, rejected) => Stack(
        clipBehavior: Clip.none,
        children: [
          LongPressDraggable<int>(
            data: entry.id,
            delay: const Duration(milliseconds: 250),
            dragAnchorStrategy: pointerDragAnchorStrategy,
            onDragEnd: (_) => onDragEnd(),
            feedback: _feedback(),
            childWhenDragging: Opacity(opacity: 0.3, child: page),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: page,
            ),
          ),
          if (barLeft)
            const Positioned(left: -10, top: 0, bottom: 30, child: _Bar()),
          if (barRight)
            const Positioned(right: -10, top: 0, bottom: 30, child: _Bar()),
        ],
      ),
    );
  }

  Widget _page() => Column(
    children: [
      Expanded(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: selected
                ? EncoreColors.amber.withValues(alpha: 0.12)
                : Colors.transparent,
            border: Border.all(
              color: selected ? EncoreColors.amber : Colors.transparent,
              width: 2.5,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageThumb(entry: entry, thumb: thumb, aspectOf: aspectOf),
              if (selected) const Positioned(top: 4, right: 4, child: _Check()),
            ],
          ),
        ),
      ),
      SizedBox(
        height: pageTileLabelHeight,
        child: Center(
          child: Text(
            '$position',
            style: EncoreText.sans(
              size: TextSize.footnote,
              weight: FontWeight.w600,
              color: selected ? EncoreColors.amber : EncoreColors.textTertiary,
            ),
          ),
        ),
      ),
    ],
  );

  /// The page lifted under the finger, centred on it.
  Widget _feedback() {
    final w = width * 0.8;
    return FractionalTranslation(
      translation: const Offset(-0.5, -0.5),
      child: SizedBox(
        width: w,
        height: w / pageTileAspect,
        child: Material(
          color: Colors.transparent,
          child: Transform.rotate(
            angle: 0.04,
            child: PageThumb(entry: entry, thumb: thumb, aspectOf: aspectOf),
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar();

  @override
  Widget build(BuildContext context) => Container(
    width: 4,
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      borderRadius: BorderRadius.circular(2),
      boxShadow: const [BoxShadow(color: Color(0x80F5B841), blurRadius: 8)],
    ),
  );
}

class _Check extends StatelessWidget {
  const _Check();

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      shape: BoxShape.circle,
      border: Border.all(color: EncoreColors.ink, width: 2),
    ),
    child: const Center(
      child: AppIcon(TablerIcons.check, size: 12, color: EncoreColors.ink),
    ),
  );
}
