import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/page_shape.dart';
import '../../../core/theme/encore_colors.dart';
import 'score_marks.dart';

/// Printed music on page [page]: boxes cut out of it (painted in [paper])
/// and music pasted onto it from other pages, rendered from the PDF. Without
/// [document] (not open yet) only the cut boxes show.
class PastedMusicLayer extends StatelessWidget {
  const PastedMusicLayer({
    required this.marks,
    required this.document,
    required this.page,
    required this.paper,
    super.key,
  });

  final ScoreMarks marks;
  final PdfDocument? document;
  final int page;
  final Color paper;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: marks,
      builder: (context, _) {
        final cuts = marks.cuts.where((c) => c.page == page).toList();
        final doc = document;
        final pastes = [
          if (doc != null) ...marks.pastes.where((p) => p.page == page),
        ];
        if (cuts.isEmpty && pastes.isEmpty) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            return Stack(
              children: [
                for (final c in cuts)
                  Positioned.fromRect(
                    rect: _scale(c.rect, size),
                    child: IgnorePointer(child: ColoredBox(color: paper)),
                  ),
                if (doc != null)
                  for (final p in pastes)
                    // At this page's scale: its source page as wide, as tall
                    // as that page's own shape needs.
                    if (Size(size.width, size.width / pageAspect(doc, p.from))
                        case final from)
                      Positioned(
                        left: p.at.dx * size.width,
                        top: p.at.dy * size.height,
                        width: p.rect.width * from.width,
                        height: p.rect.height * from.height,
                        child: IgnorePointer(
                          child: MusicClip(
                            document: doc,
                            page: p.from,
                            rect: p.rect,
                            pageSize: from,
                            paper: paper,
                          ),
                        ),
                      ),
              ],
            );
          },
        );
      },
    );
  }

  static Rect _scale(Rect r, Size s) => Rect.fromLTWH(
    r.left * s.width,
    r.top * s.height,
    r.width * s.width,
    r.height * s.height,
  );
}

/// [rect] (page fractions) of PDF page [page], drawn at [pageSize] scale,
/// with a faint amber edge so pasted music reads as an addition.
class MusicClip extends StatelessWidget {
  const MusicClip({
    required this.document,
    required this.page,
    required this.rect,
    required this.pageSize,
    required this.paper,
    this.outlined = true,
    super.key,
  });

  final PdfDocument document;
  final int page;
  final Rect rect;
  final Size pageSize;
  final Color paper;

  /// A faint amber edge (pasted music); off for reflowed systems.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: outlined
            ? Border.all(color: EncoreColors.amber.withValues(alpha: 0.6))
            : null,
      ),
      child: ColoredBox(
        color: paper,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: pageSize.width,
            maxWidth: pageSize.width,
            minHeight: pageSize.height,
            maxHeight: pageSize.height,
            child: Transform.translate(
              offset: Offset(
                -rect.left * pageSize.width,
                -rect.top * pageSize.height,
              ),
              child: PdfPageView(
                document: document,
                pageNumber: page + 1,
                decoration: const BoxDecoration(color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
