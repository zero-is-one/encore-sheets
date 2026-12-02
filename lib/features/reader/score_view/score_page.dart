import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/cached_page_view.dart';
import '../reader_models.dart';

/// One rendered PDF page on its paper, with [overlay] (ink and marks) over
/// it. The drawing comes from [CachedPageView], painted in the paper's tone.
class ScorePage extends StatelessWidget {
  const ScorePage({
    required this.document,
    required this.pageNumber,
    required this.paper,
    this.shadow = false,
    this.overlay,
    this.crop,
    this.angle = 0,
    this.reader = false,
    super.key,
  });

  /// A page of the reader, whose size pages are drawn ahead at.
  final bool reader;

  /// The part of the page to show (page fractions), enlarged to fill it,
  /// and a straightening turn in degrees. Ink and marks turn with it.
  final Rect? crop;
  final double angle;

  final PdfDocument document;

  /// 1-based page number.
  final int pageNumber;
  final Paper paper;
  final bool shadow;

  /// Drawn over the page, in its bounds (marks such as links and buttons).
  final Widget? overlay;

  /// US Letter.
  static const double aspectRatio = 8.5 / 11;

  @override
  Widget build(BuildContext context) {
    final page = CachedPageView(
      document: document,
      pageNumber: pageNumber,
      tone: paper.matrix,
      blank: paper.blank,
      reader: reader,
    );
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paper.color,
          borderRadius: shadow ? BorderRadius.circular(3) : null,
          boxShadow: shadow
              ? const [
                  BoxShadow(
                    color: Color(0x73000000),
                    blurRadius: 40,
                    offset: Offset(0, 14),
                  ),
                ]
              : null,
        ),
        child: ClipRect(
          child: _cropped(
            Stack(fit: StackFit.expand, children: [page, ?overlay]),
          ),
        ),
      ),
    );
  }
}

extension on ScorePage {
  Widget _cropped(Widget child) {
    final c = crop;
    if ((c == null || c == const Rect.fromLTRB(0, 0, 1, 1)) && angle == 0) {
      return child;
    }
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final r = c ?? const Rect.fromLTRB(0, 0, 1, 1);
        // Enlarge the crop box evenly until it meets the page's edges.
        final scale =
            1 / (r.width > r.height ? r.width : r.height).clamp(0.05, 1.0);
        final centre = Offset(
          r.center.dx * size.width,
          r.center.dy * size.height,
        );
        final m = Matrix4.identity()
          ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1)
          ..rotateZ(angle * 3.1415926535 / 180)
          ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
        return Transform(transform: m, child: child);
      },
    );
  }
}
