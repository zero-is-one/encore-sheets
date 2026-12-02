import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'page_renders.dart';

/// A PDF page drawn from [PageRenders]: fitted in its box without changing
/// shape, on [blank] until its drawing is ready.
class CachedPageView extends StatefulWidget {
  const CachedPageView({
    required this.document,
    required this.pageNumber,
    required this.blank,
    this.tone,
    this.reader = false,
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

  /// A page of the reader: its box sets the size pages are drawn ahead at
  /// ([PageRenders.readerBox]).
  final bool reader;

  @override
  State<CachedPageView> createState() => _CachedPageViewState();
}

class _CachedPageViewState extends State<CachedPageView> {
  PageRenderKey? _key;
  ui.Image? _image;
  bool _exact = false;

  PageRenders get _renders => PageRenders.shared;

  @override
  void initState() {
    super.initState();
    _renders.changes.addListener(_onDrawn);
  }

  @override
  void dispose() {
    _renders.changes.removeListener(_onDrawn);
    if (_key case final k? when !_exact) _renders.release(k);
    _image?.dispose();
    super.dispose();
  }

  /// A drawing was added: if it's of this page, show it. Drawings of other
  /// pages leave this one alone.
  void _onDrawn() {
    final key = _key;
    final added = _renders.lastAdded;
    if (_exact || key == null || added == null) return;
    if (added.document != key.document || added.page != key.page) return;
    setState(() => _take(key));
  }

  void _take(PageRenderKey key) {
    final got = _renders.take(key);
    final old = _image;
    _image = got?.image;
    _exact = got?.exact ?? false;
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
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        if (size.isEmpty || !size.isFinite) return const SizedBox.shrink();
        final pixels = size * dpr;
        if (widget.reader) _renders.readerBox = pixels;
        final key = (
          document: widget.document,
          page: widget.pageNumber,
          width: PageRenders.widthFor(page, pixels),
        );
        if (key != _key) {
          if (_key case final k? when !_exact) _renders.release(k);
          _key = key;
          _take(key);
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
