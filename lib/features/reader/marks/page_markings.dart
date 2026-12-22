import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../annotation/ink/ink_model.dart';
import '../annotation/ink/ink_painter.dart';
import '../reader_models.dart';
import 'pasted_music_layer.dart';
import 'score_marks.dart';

/// Everything marked on page [page] (0-based) of score [scoreId], as the
/// reader draws it: boxes cut out of the printed music, music pasted from
/// other pages, and the visible ink. For pages shown outside the reader's
/// own view: thumbnails, previews, pickers and covers. Lay it over the
/// whole page.
class PageMarkings extends StatelessWidget {
  const PageMarkings({
    required this.scoreId,
    required this.document,
    required this.page,
    this.paper = Paper.white,
    this.layers,
    super.key,
  });

  final int scoreId;

  /// The open PDF: null draws the ink and cut boxes only (pasted music
  /// needs the pages).
  final PdfDocument? document;
  final int page;

  /// The paper the page is on: cut-outs are painted in its color, and ink
  /// takes its text tone.
  final Paper paper;

  /// Draws just these layers (by id) instead of the visible ones.
  final Set<int>? layers;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        PastedMusicLayer(
          marks: ScoreMarks.of(scoreId),
          document: document,
          page: page,
          paper: paper.color,
        ),
        InkLayer(
          ink: ScoreInk.of(scoreId),
          page: page,
          tone: paper.inkTone,
          layers: layers,
        ),
      ],
    ),
  );
}
