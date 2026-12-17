import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../page_editor_model.dart';
import 'page_thumb.dart';
import 'page_tile.dart';

/// Target tile width: about two columns on a phone-sized portrait window,
/// four to five on a tablet, more on a wide desktop window.
const _tileWidth = 170.0;
const _gap = 20.0;
const _pad = 24.0;

/// How near the top or bottom edge a drag scrolls the grid.
const _edge = 48.0;

/// Grid of every page, columns following the window width. The last cell
/// is a dashed "Insert pages" tile, which is also the drop spot for "end".
/// Holding dragged pages near the top or bottom edge scrolls it.
class PageGrid extends StatefulWidget {
  const PageGrid({
    required this.model,
    required this.thumb,
    required this.onInsert,
    this.aspectOf,
    this.bottomInset = 0,
    super.key,
  });

  final PageEditorModel model;
  final PageThumbBuilder thumb;
  final VoidCallback onInsert;

  /// Each source page's shape, for its thumbnail.
  final PageAspectOf? aspectOf;

  /// Room left under the last row (for the floating action bar).
  final double bottomInset;

  @override
  State<PageGrid> createState() => _PageGridState();
}

class _PageGridState extends State<PageGrid> {
  /// Where the dragged pages would land (0..length), while dragging over
  /// the grid.
  int? _insertAt;

  /// The finger on the screen, while dragging.
  Offset? _pointer;
  EdgeDraggingAutoScroller? _scroller;
  var _cells = const _Cells(cols: 2, width: 1, height: 1);

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  /// Every change to the model rebuilds the grid, so this ends the drag
  /// here however it ended there: dropped, let go outside, or cut short by
  /// an undo.
  @override
  void didUpdateWidget(PageGrid old) {
    super.didUpdateWidget(old);
    if (widget.model.dragging) return;
    _scroller?.stopAutoScroll();
    _scroller = null;
    _pointer = null;
    _insertAt = null;
  }

  void _lift(ScrollableState scrollable, int id) {
    _scroller = EdgeDraggingAutoScroller(
      scrollable,
      // It keeps going only while told the finger is still at the edge.
      onScrollViewScrolled: () {
        if (_pointer case final pointer? when mounted) _drag(pointer);
      },
      velocityScalar: 50,
    );
    widget.model.lift(id);
  }

  void _drag(Offset pointer) {
    if (!widget.model.dragging) return;
    _pointer = pointer;
    _scroller?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: pointer, width: 1, height: _edge * 2),
    );
    _aim();
  }

  /// Finds where the pages would land now. Also called as the grid scrolls
  /// under a finger that holds still.
  void _aim() {
    final (pointer, scroller) = (_pointer, _scroller);
    final box = context.findRenderObject();
    if (pointer == null || scroller == null || box is! RenderBox) return;
    final at = box.globalToLocal(pointer);
    final insertAt = box.size.contains(at)
        ? _cells.insertAt(
            at.translate(0, scroller.scrollable.position.pixels),
            widget.model.pages.length,
          )
        : null;
    if (_insertAt != insertAt) setState(() => _insertAt = insertAt);
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.model.pages;
    return LayoutBuilder(
      builder: (context, c) {
        final inner = c.maxWidth - _pad * 2;
        final cols = ((inner + _gap) / (_tileWidth + _gap)).floor().clamp(
          2,
          12,
        );
        final w = (inner - _gap * (cols - 1)) / cols;
        // Tile padding (6 + 2.5 border each side) around a portrait page.
        final h = (w - 17) / pageTileAspect + 17 + pageTileLabelHeight;
        _cells = _Cells(cols: cols, width: w, height: h);
        // Pages are the music's order: left to right in every language.
        return Directionality(
          textDirection: TextDirection.ltr,
          child: DragTarget<int>(
            onAcceptWithDetails: (_) => widget.model.drop(_insertAt),
            builder: (context, _, _) =>
                NotificationListener<ScrollUpdateNotification>(
                  onNotification: (_) {
                    _aim();
                    return false;
                  },
                  child: _grid(pages, cols, w, h),
                ),
          ),
        );
      },
    );
  }

  Widget _grid(List<PageEntry> pages, int cols, double w, double h) {
    final selected = [
      for (final p in pages)
        if (widget.model.isSelected(p.id)) p,
    ];
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(_pad, _pad, _pad, _pad + widget.bottomInset),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: _gap,
        crossAxisSpacing: _gap,
        childAspectRatio: w / h,
      ),
      itemCount: pages.length + 1,
      itemBuilder: (context, i) {
        if (i == pages.length) return _endTile(pages.length);
        final entry = pages[i];
        final at = _insertAt;
        return PageTile(
          key: ValueKey(entry.id),
          entry: entry,
          position: i + 1,
          selected: widget.model.isSelected(entry.id),
          thumb: widget.thumb,
          aspectOf: widget.aspectOf,
          width: w,
          others: [
            if (widget.model.isSelected(entry.id))
              for (final p in selected)
                if (p.id != entry.id) p,
          ],
          lifted: widget.model.isLifted(entry.id),
          canDrag: !widget.model.dragging,
          barLeft: at == i,
          barRight:
              at == i + 1 && ((i + 1) % cols == 0 || i == pages.length - 1),
          onTap: () => widget.model.toggle(entry.id),
          onDragStarted: () => _lift(Scrollable.of(context), entry.id),
          onDragUpdate: _drag,
          // Does nothing after a drop.
          onDragEnd: widget.model.drop,
        );
      },
    );
  }

  Widget _endTile(int length) {
    final aimed = _insertAt == length;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8.5),
            child: DashedBox(
              radius: 6,
              color: aimed ? EncoreColors.amber : EncoreColors.fillStrong,
              child: Tap(
                onTap: widget.onInsert,
                radius: 6,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        TablerIcons.plus,
                        size: 18,
                        color: EncoreColors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        aimed
                            ? context.l10n.pagesMoveToEnd
                            : context.l10n.pagesInsertPages,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          weight: FontWeight.w500,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: pageTileLabelHeight),
      ],
    );
  }
}

/// Where the grid's cells are, to find the gap under a finger.
class _Cells {
  const _Cells({required this.cols, required this.width, required this.height});

  final int cols;
  final double width;
  final double height;

  /// The position (0..[length]) nearest to [at], in the grid's own scrolled
  /// coordinates: before or after a page by which half the finger is on.
  int insertAt(Offset at, int length) {
    final row = ((at.dy - _pad + _gap / 2) / (height + _gap)).floor();
    final col = ((at.dx - _pad + width / 2 + _gap) / (width + _gap)).floor();
    return (math.max(row, 0) * cols + col.clamp(0, cols)).clamp(0, length);
  }
}
