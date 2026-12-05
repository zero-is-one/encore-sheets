import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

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

  /// Colour matrix the drawing is painted through (the paper's tone). The
  /// GPU applies it as the page is painted: no second drawing per tone.
  final List<double>? tone;

  @override
  State<CachedPageView> createState() => _CachedPageViewState();
}

class _CachedPageViewState extends State<CachedPageView> {
  PageRenderKey? _key;
  ui.Image? _image;
  VoidCallback? _unwatch;
  ValueChanged<PageRenderDemand>? _prioritize;

  PageRenders get _renders => PageRenders.shared;

  @override
  void dispose() {
    _unwatch?.call();
    _image?.dispose();
    super.dispose();
  }

  void _watch(PageRenderKey key, PageRenderDemand demand) {
    _unwatch?.call();
    _unwatch = null;
    _prioritize = null;
    final oldKey = _key;
    _key = key;
    final samePage =
        oldKey?.document == key.document && oldKey?.page == key.page;
    final currentWidth = samePage ? (_image?.width ?? 0) : 0;
    if (currentWidth >= key.width) return;

    final cached = _renders.take(key);
    if (!samePage || (cached?.image.width ?? 0) > currentWidth) {
      _replaceImage(cached?.image);
    } else {
      cached?.image.dispose();
    }
    if (cached?.sufficient == true) return;
    final watch = _renders.watch(key, demand, (image) {
      setState(() => _replaceImage(image));
    }, hasPreview: _image != null);
    _unwatch = watch.release;
    _prioritize = watch.prioritize;
  }

  void _replaceImage(ui.Image? image) {
    final old = _image;
    _image = image;
    // The old handle may still be painting this frame.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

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
        final pixels = size * dpr;

        final key = (
          document: widget.document,
          page: widget.pageNumber,
          width: PageRenders.widthFor(page, pixels),
        );
        if (key != _key) {
          _watch(key, demand);
        } else {
          _prioritize?.call(demand);
        }
        final image = _image;
        return Center(
          child: AspectRatio(
            aspectRatio: page.width / page.height,
            child: image == null
                ? ColoredBox(color: widget.blank)
                : CustomPaint(
                    painter: _PagePainter(image, widget.tone),
                    size: Size.infinite,
                  ),
          ),
        );
      },
    );
  }
}

/// [image] stretched over the box, through the paper's [tone].
class _PagePainter extends CustomPainter {
  _PagePainter(this.image, this.tone);

  final ui.Image image;
  final List<double>? tone;

  @override
  void paint(Canvas canvas, Size size) {
    final t = tone;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (t != null) paint.colorFilter = ColorFilter.matrix(t);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      paint,
    );
  }

  @override
  bool shouldRepaint(_PagePainter old) =>
      !identical(old.image, image) || !identical(old.tone, tone);
}
