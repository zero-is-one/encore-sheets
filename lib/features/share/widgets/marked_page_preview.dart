import 'package:material_ui/material_ui.dart';

import '../../../core/models/score.dart';
import '../../../core/pdf/measured_pages.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/widgets/score_document.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/score_layers.dart';
import '../../reader/marks/page_markings.dart';
import '../../reader/reader_models.dart' show Paper;
import '../../reader/score_view/score_page.dart';
import '../page_choice.dart';

/// A page of [score] as it will be sent, with only the markings on
/// [layers]: the first of [pages] with any marks on it.
class MarkedPagePreview extends StatelessWidget {
  const MarkedPagePreview({
    required this.score,
    required this.pages,
    required this.layers,
    super.key,
  });

  final Score score;
  final PageRange? pages;
  final Set<int>? layers;

  @override
  Widget build(BuildContext context) => ScoreDocumentBuilder(
    score: score,
    builder: (context, doc) {
      final count = doc?.pages.length ?? 0;
      if (doc == null || count == 0) {
        return const AspectRatio(
          aspectRatio: 0.72,
          child: ColoredBox(color: Colors.white),
        );
      }
      final (:from, :to) = clampPages(pages ?? (from: 0, to: count - 1), count);
      final ink = ScoreInk.of(score.id);
      var page = from;
      for (var i = from; i <= to; i++) {
        if (ink.drawOrder(ink.on(i), only: layers).isNotEmpty) {
          page = i;
          break;
        }
      }
      return MeasuredPages(
        document: doc,
        builder: (_) => AspectRatio(
          aspectRatio: pageAspect(doc, page),
          child: ScorePage(
            document: doc,
            pageNumber: page + 1,
            paper: Paper.white,
            overlay: PageMarkings(
              scoreId: score.id,
              document: doc,
              page: page,
              layers: layers,
            ),
          ),
        ),
      );
    },
  );
}
