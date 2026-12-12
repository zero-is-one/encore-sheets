import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'page_render_watch.dart';
import 'page_renders.dart';
import 'page_sharpness.dart';

/// A PDF page drawn from [PageRenders]: fitted in its box without changing
/// shape, on [blank] until its drawing is ready.
class CachedPageView extends StatefulWidget {
  const CachedPageView({
    required this.document,
    required this.pageNumber,
    required this.blank,
    this.tone,
    super.key,
  });

  final PdfDocument document;

  /// 1-based.
  final int pageNumber;

  /// Shown where the page is until it's drawn (the paper, toned).
  final Color blank;

  /// Color matrix the drawing is painted through (the paper's tone). The
  /// GPU applies it as the page is painted: no second drawing per tone.
  final List<double>? tone;

  @override
  State<CachedPageView> createState() => _CachedPageViewState();
}

class _CachedPageViewState extends State<CachedPageView>
    with PageRenderWatch<CachedPageView> {
  @override
  Widget build(BuildContext context) {
    final pages = widget.document.pages;
    if (widget.pageNumber < 1 || widget.pageNumber > pages.length) {
      return const SizedBox.expand();
    }
    final page = pages[widget.pageNumber - 1];
    // Zoomed in, drawn with more pixels so it stays crisp ([PageSharpness]).
    final dpr =
        MediaQuery.devicePixelRatioOf(context) * PageSharpness.of(context);
    final demand = PageSharpness.demandOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        if (size.isEmpty || !size.isFinite) return const SizedBox.shrink();
        watchPage((
          document: widget.document,
          page: widget.pageNumber,
          width: PageRenders.widthFor(page, size * dpr),
        ), demand);
        final image = pageImage;
        return Center(
          child: AspectRatio(
            aspectRatio: page.width / page.height,
            child: image == null
                ? ColoredBox(color: widget.blank)
                : CustomPaint(
                    painter: PageImagePainter(image, tone: widget.tone),
                    size: Size.infinite,
                  ),
          ),
        );
      },
    );
  }
}

/// [source] (fractions of the page; the whole page when null) of a page's
/// drawing [image], stretched over the box, through the paper's [tone].
class PageImagePainter extends CustomPainter {
  PageImagePainter(this.image, {this.tone, this.source});

  final ui.Image image;
  final List<double>? tone;
  final Rect? source;

  @override
  void paint(Canvas canvas, Size size) {
    final t = tone;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (t != null) paint.colorFilter = ColorFilter.matrix(t);
    final w = image.width.toDouble();
    final h = image.height.toDouble();
    final s = source;
    canvas.drawImageRect(
      image,
      s == null
          ? Rect.fromLTWH(0, 0, w, h)
          : Rect.fromLTRB(s.left * w, s.top * h, s.right * w, s.bottom * h),
      Offset.zero & size,
      paint,
    );
  }

  @override
  bool shouldRepaint(PageImagePainter old) =>
      !identical(old.image, image) ||
      !identical(old.tone, tone) ||
      old.source != source;
}
