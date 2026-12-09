import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/widgets/score_cover.dart';
import '../../../core/widgets/score_document.dart';
import '../annotation/ink/ink_model.dart';
import 'page_markings.dart';
import 'score_marks.dart';

/// [score]'s cover ([ScoreCover]) with the markings of its first page.
class MarkedScoreCover extends StatelessWidget {
  const MarkedScoreCover({required this.score, this.shadow = true, super.key});

  final Score score;
  final bool shadow;

  @override
  Widget build(BuildContext context) => ScoreCover(
    score: score,
    shadow: shadow,
    markings: _CoverMarkings(score: score),
  );
}

/// The markings of [score]'s first page, for its cover. Ink and cut boxes
/// need no PDF, so most covers draw straight away. The PDF is opened only
/// when the page has music pasted onto it, or markings saved the old way
/// to convert first.
class _CoverMarkings extends StatelessWidget {
  const _CoverMarkings({required this.score});

  final Score score;

  @override
  Widget build(BuildContext context) {
    final marks = ScoreMarks.of(score.id);
    final ink = ScoreInk.of(score.id);
    return ListenableBuilder(
      listenable: marks,
      builder: (context, _) {
        final needsPdf =
            marks.sheetSpace ||
            ink.sheetSpace ||
            marks.pastes.any((p) => p.page == 0);
        if (!needsPdf || Library.isMissing(score)) {
          return PageMarkings(scoreId: score.id, document: null, page: 0);
        }
        return PdfDocumentViewBuilder(
          documentRef: scoreDocumentRef(score),
          builder: (context, document) =>
              PageMarkings(scoreId: score.id, document: document, page: 0),
        );
      },
    );
  }
}
