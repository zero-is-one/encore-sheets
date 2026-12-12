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

/// Grid of every page, columns following the window width. The last cell
/// is a dashed "Insert pages" tile, which is also the drop spot for "end".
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
  /// Where a dragged page would land (0..length), while dragging.
  int? _insertAt;

  void _hover(int at) {
    if (_insertAt != at) setState(() => _insertAt = at);
  }

  void _drop(int id) {
    final at = _insertAt;
    setState(() => _insertAt = null);
    if (at != null) widget.model.move(id, at);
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
        // Pages are the music's order: left to right in every language.
        return Directionality(
          textDirection: TextDirection.ltr,
          child: _grid(pages, cols, w, h),
        );
      },
    );
  }

  Widget _grid(
    List<PageEntry> pages,
    int cols,
    double w,
    double h,
  ) => GridView.builder(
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
        barLeft: at == i,
        barRight: at == i + 1 && ((i + 1) % cols == 0 || i == pages.length - 1),
        onTap: () => widget.model.toggle(entry.id),
        onHover: (after) => _hover(i + (after ? 1 : 0)),
        onDrop: _drop,
        onDragEnd: () {
          if (_insertAt != null) setState(() => _insertAt = null);
        },
      );
    },
  );

  Widget _endTile(int length) => DragTarget<int>(
    onWillAcceptWithDetails: (d) => true,
    onMove: (_) => _hover(length),
    onAcceptWithDetails: (d) => _drop(d.data),
    builder: (context, candidates, rejected) => Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8.5),
            child: DashedBox(
              radius: 6,
              color: candidates.isNotEmpty
                  ? EncoreColors.amber
                  : EncoreColors.fillStrong,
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
                        candidates.isNotEmpty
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
    ),
  );
}
