import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'cached_page_view.dart';
import 'page_render_watch.dart';
import 'page_renders.dart';
import 'page_sharpness.dart';

/// Part of a PDF page: [source] (page fractions) of page [pageNumber]
/// stretched over its box, as cut from the page drawn [pageSize] large.
/// Painted from the page's one shared drawing ([PageRenders]): every part
/// cut from the same page (Reflow's systems, pasted music) shares it, and
/// none draws the PDF itself. [blank] shows until it's drawn.
class PageClipView extends StatefulWidget {
  const PageClipView({
    required this.document,
    required this.pageNumber,
    required this.source,
    required this.pageSize,
    required this.blank,
    super.key,
  });

  final PdfDocument document;

  /// 1-based.
  final int pageNumber;
  final Rect source;

  /// The whole page's size on screen, that [source] is cut from.
  final Size pageSize;
  final Color blank;

  @override
  State<PageClipView> createState() => _PageClipViewState();
}

class _PageClipViewState extends State<PageClipView>
    with PageRenderWatch<PageClipView> {
  @override
  Widget build(BuildContext context) {
    final pages = widget.document.pages;
    final whole = widget.pageSize;
    if (widget.pageNumber < 1 ||
        widget.pageNumber > pages.length ||
        whole.isEmpty ||
        !whole.isFinite) {
      return ColoredBox(color: widget.blank);
    }
    final page = pages[widget.pageNumber - 1];
    final dpr =
        MediaQuery.devicePixelRatioOf(context) * PageSharpness.of(context);
    watchPage((
      document: widget.document,
      page: widget.pageNumber,
      width: PageRenders.widthFor(page, whole * dpr),
    ), PageSharpness.demandOf(context));
    final image = pageImage;
    return image == null
        ? ColoredBox(color: widget.blank)
        : CustomPaint(
            painter: PageImagePainter(image, source: widget.source),
            size: Size.infinite,
          );
  }
}
