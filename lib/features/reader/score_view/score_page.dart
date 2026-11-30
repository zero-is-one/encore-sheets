import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../reader_models.dart';

/// One rendered PDF page on its paper, with [overlay] (ink and marks) over
/// it.
class ScorePage extends StatelessWidget {
  const ScorePage({
    required this.document,
    required this.pageNumber,
    required this.paper,
    this.shadow = false,
    this.overlay,
    super.key,
  });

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
        child: Stack(fit: StackFit.expand, children: [page, ?overlay]),
      ),
    );
  }
}
