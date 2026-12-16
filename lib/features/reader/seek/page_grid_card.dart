import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/pdf/measured_pages.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../marks/page_markings.dart';
import '../reader_models.dart';
import '../score_view/score_page.dart';
import 'page_grid_layout.dart';
import 'seek_pages.dart';

/// Every page as a thumbnail, opened from the seek bar's grid button or
/// page count. In a setlist the pages run piece by piece under each
/// piece's title. It opens scrolled to the current page, which is
/// outlined. Tapping a page goes there and closes the grid. Thumbnails are
/// built as they scroll into view, so a long book opens as fast as a short
/// piece.
class PageGridCard extends StatefulWidget {
  const PageGridCard({
    required this.pages,
    required this.title,
    required this.paper,
    required this.onClose,
    super.key,
  });

  final SeekPages pages;

  /// The score's title, or the setlist's name.
  final String title;
  final Paper paper;
  final VoidCallback onClose;

  @override
  State<PageGridCard> createState() => _PageGridCardState();
}

class _PageGridCardState extends State<PageGridCard> {
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  void _pick(int i) {
    widget.onClose();
    widget.pages.onSeek(i);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            child: const ColoredBox(color: EncoreColors.scrim),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FrostedPanel(
              width: screen.width.clamp(0, 960).toDouble(),
              radius: 24,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: SizedBox(
                height: screen.height * 0.82,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),
                    const SizedBox(height: 12),
                    Expanded(child: LayoutBuilder(builder: _grid)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header() => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.commonPageCount(widget.pages.count).toUpperCase(),
              style: EncoreText.label(),
            ),
            const SizedBox(height: 2),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.serif(size: TextSize.headline),
            ),
          ],
        ),
      ),
      RoundIconButton(
        icon: TablerIcons.x,
        tooltip: context.l10n.commonClose,
        size: 36,
        iconSize: 14,
        background: EncoreColors.fillRaised,
        onTap: widget.onClose,
      ),
    ],
  );

  Widget _grid(BuildContext context, BoxConstraints box) {
    final pages = widget.pages;
    final layout = PageGridLayout(
      width: box.maxWidth,
      count: pages.count,
      sections: pages.gridSections?.call() ?? const [],
    );
    // Open with the current page's row a little below the top.
    final start = layout.offsetOf(pages.page) - layout.rowHeight * 0.4;
    final scroll = _scroll ??= ScrollController(
      initialScrollOffset: start.clamp(0, double.infinity),
    );
    return CustomScrollView(
      controller: scroll,
      slivers: [
        for (var s = 0; s < layout.sections.length; s++) ...[
          if (layout.titled)
            SliverToBoxAdapter(
              child: SizedBox(
                height: PageGridLayout.headerHeight,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      layout.sections[s].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        weight: FontWeight.w600,
                        color: EncoreColors.amber,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          _section(layout, s),
          const SliverToBoxAdapter(
            child: SizedBox(height: PageGridLayout.spacing),
          ),
        ],
      ],
    );
  }

  Widget _section(PageGridLayout layout, int s) {
    final r = layout.rangeOf(s);
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: layout.columns,
        mainAxisSpacing: PageGridLayout.spacing,
        crossAxisSpacing: PageGridLayout.spacing,
        mainAxisExtent: layout.rowHeight,
      ),
      itemCount: r.end - r.start,
      itemBuilder: (context, k) => _PageTile(
        pages: widget.pages,
        index: r.start + k,
        number: k + 1,
        paper: widget.paper,
        onTap: () => _pick(r.start + k),
      ),
    );
  }
}

/// One thumbnail, at its page's shape, and its page number; the
/// current page is outlined.
class _PageTile extends StatelessWidget {
  const _PageTile({
    required this.pages,
    required this.index,
    required this.number,
    required this.paper,
    required this.onTap,
  });

  final SeekPages pages;
  final int index;

  /// Page number within its piece (or score).
  final int number;
  final Paper paper;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final current = index == pages.page;

    return Tap(
      onTap: onTap,
      radius: 8,
      child: Column(
        children: [
          Expanded(
            // The cell is Letter-shaped; the page fits inside at its own.
            child: pages.preview(
              index,
              (shown) => MeasuredPages(
                document: shown.document,
                builder: (context) => Center(
                  child: AspectRatio(
                    aspectRatio: pageAspect(shown.document, shown.page),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: current
                              ? EncoreColors.amber
                              : EncoreColors.border,
                          width: current ? 3 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: ScorePage(
                          document: shown.document,
                          pageNumber: shown.page + 1,
                          paper: paper,
                          overlay: PageMarkings(
                            scoreId: shown.score,
                            document: shown.document,
                            page: shown.page,
                            paper: paper,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: PageGridLayout.labelHeight,
            child: Center(
              child: Text(
                '$number',
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: current ? FontWeight.w700 : FontWeight.w500,
                  color: current
                      ? EncoreColors.amber
                      : EncoreColors.textTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
