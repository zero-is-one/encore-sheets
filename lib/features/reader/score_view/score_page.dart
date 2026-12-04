import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/cached_page_view.dart';
import '../../../core/pdf/page_shape.dart';
import '../reader_models.dart';
import 'page_shadow.dart';

/// One rendered PDF page at its own shape, with [overlay] (ink and marks)
/// over it. The drawing comes from [CachedPageView], painted in the
/// paper's tone. Cropped, it takes the shape of the part it shows.
class ScorePage extends StatelessWidget {
  const ScorePage({
    required this.document,
    required this.pageNumber,
    required this.paper,
    this.shadow = false,
    this.overlay,
    this.crop,
    this.angle = 0,

    super.key,
  });

  /// The part of the page to show (page fractions), enlarged to fill the
  /// page's box, and a straightening turn in degrees. Ink and marks turn
  /// with it.
  final Rect? crop;
  final double angle;

  final PdfDocument document;

  /// 1-based page number.
  final int pageNumber;
  final Paper paper;
  final bool shadow;

  /// Drawn over the page, in its bounds (marks such as links and buttons),
  /// which are the whole page's even when it's cropped.
  final Widget? overlay;

  /// The page's width over height as it shows: the crop's shape.
  double get aspect => shownAspect(pageAspect(document, pageNumber - 1), crop);

  @override
  Widget build(BuildContext context) {
    final page = CachedPageView(
      document: document,
      pageNumber: pageNumber,
      tone: paper.matrix,
      blank: paper.blank,
    );
    final sheet = DecoratedBox(
      decoration: BoxDecoration(
        color: paper.color,
        borderRadius: shadow ? BorderRadius.circular(3) : null,
      ),
      child: ClipRect(
        child: _cropped(
          Stack(fit: StackFit.expand, children: [page, ?overlay]),
        ),
      ),
    );
    return AspectRatio(
      aspectRatio: aspect,
      child: shadow ? PageShadow(child: sheet) : sheet,
    );
  }
}

extension on ScorePage {
  /// [child] (the whole page) laid out large enough that the crop fills
  /// the box, the crop's middle at the box's, turned by [angle].
  Widget _cropped(Widget child) {
    final c = cropBox(crop);
    if (c == const Rect.fromLTRB(0, 0, 1, 1) && angle == 0) return child;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final whole = Size(size.width / c.width, size.height / c.height);
        final m = Matrix4.identity()
          ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
          ..rotateZ(angle * 3.1415926535 / 180)
          ..translateByDouble(
            -c.center.dx * whole.width,
            -c.center.dy * whole.height,
            0,
            1,
          );
        return OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: whole.width,
          maxWidth: whole.width,
          minHeight: whole.height,
          maxHeight: whole.height,
          child: Transform(transform: m, child: child),
        );
      },
    );
  }
}
