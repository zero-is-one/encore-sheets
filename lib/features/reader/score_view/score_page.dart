import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/theme/encore_theme.dart';
import '../reader_models.dart';

/// One rendered PDF page on its paper, with the sample annotations of the
/// design reference drawn on page 1.
class ScorePage extends StatelessWidget {
  const ScorePage({
    required this.document,
    required this.pageNumber,
    required this.paper,
    this.shadow = false,
    this.annotations = true,
    this.overlay,
    super.key,
  });

  final PdfDocument document;

  /// 1-based page number.
  final int pageNumber;
  final Paper paper;
  final bool shadow;
  final bool annotations;

  /// Drawn over the page, in its bounds (marks such as links and buttons).
  final Widget? overlay;

  /// US Letter.
  static const double aspectRatio = 8.5 / 11;

  @override
  Widget build(BuildContext context) {
    Widget page = PdfPageView(
      document: document,
      pageNumber: pageNumber,
      decoration: const BoxDecoration(color: Colors.white),
    );
    final filter = paper.filter;
    if (filter != null) page = ColorFiltered(colorFilter: filter, child: page);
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
        child: Stack(
          fit: StackFit.expand,
          children: [
            page,
            if (annotations && pageNumber == 1) const _SampleAnnotations(),
            ?overlay,
          ],
        ),
      ),
    );
  }
}

/// Handwritten notes from the design: a lesson note, "lighter LH ↓", and a
/// highlighted "rit." — positioned as fractions of the page.
class _SampleAnnotations extends StatelessWidget {
  const _SampleAnnotations();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final k = w / 800; // annotation sizes are designed for an 800px page
        Widget at(double x, double y, Widget child) =>
            Positioned(left: x * w, top: y * h, child: child);
        return Stack(
          children: [
            at(
              0.07,
              0.022,
              Transform.rotate(
                angle: -0.035,
                child: Text(
                  'Lesson 3 — memorize A section',
                  style: EncoreText.hand(
                    size: 19 * k,
                    color: const Color(0xFF737373),
                  ),
                ),
              ),
            ),
            at(
              0.585,
              0.265,
              Transform.rotate(
                angle: -0.05,
                child: Text(
                  'lighter LH ↓',
                  style: EncoreText.hand(
                    size: 20 * k,
                    color: const Color(0xFF2563EB),
                  ),
                ),
              ),
            ),
            at(
              0.775,
              0.616,
              Container(
                width: 0.155 * w,
                height: 14 * k,
                decoration: BoxDecoration(
                  color: const Color(0x73FDE047),
                  borderRadius: BorderRadius.circular(7 * k),
                ),
              ),
            ),
            at(
              0.8,
              0.572,
              Text(
                'rit.',
                style: EncoreText.hand(
                  size: 26 * k,
                  color: const Color(0xFFDC2626),
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }
}
