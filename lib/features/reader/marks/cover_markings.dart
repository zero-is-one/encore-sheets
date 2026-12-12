import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/widgets/score_cover.dart';
import '../../../core/widgets/score_document.dart';
import '../annotation/ink/ink_model.dart';
import '../annotation/ink/ink_painter.dart';
import '../reader_models.dart';
import 'pasted_music_layer.dart';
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
/// when the page has music pasted onto it. Only page 0's ink is read
/// ([ScoreInk.cover]), not the whole score's.
class _CoverMarkings extends StatelessWidget {
  const _CoverMarkings({required this.score});

  final Score score;

  @override
  Widget build(BuildContext context) {
    final marks = ScoreMarks.of(score.id);
    return ListenableBuilder(
      listenable: marks,
      builder: (context, _) {
        final needsPdf = marks.pastes.any((p) => p.page == 0);
        if (!needsPdf || Library.isMissing(score)) {
          return _FirstPage(score: score, document: null);
        }
        return PdfDocumentViewBuilder(
          documentRef: scoreDocumentRef(score),
          builder: (context, document) =>
              _FirstPage(score: score, document: document),
        );
      },
    );
  }
}

/// Page 0's markings, as `PageMarkings` draws them on white paper.
class _FirstPage extends StatelessWidget {
  const _FirstPage({required this.score, required this.document});

  final Score score;
  final PdfDocument? document;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        PastedMusicLayer(
          marks: ScoreMarks.of(score.id),
          document: document,
          page: 0,
          paper: Paper.white.color,
        ),
        InkLayer(
          ink: ScoreInk.cover(score.id),
          page: 0,
          tone: Paper.white.inkTone,
        ),
      ],
    ),
  );
}
