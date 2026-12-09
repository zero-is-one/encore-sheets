import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../annotation/ink/ink_model.dart';
import '../annotation/ink/ink_painter.dart';
import '../reader_models.dart';
import 'page_space.dart';
import 'pasted_music_layer.dart';
import 'score_marks.dart';

/// Everything marked on page [page] (0-based) of score [scoreId], as the
/// reader draws it: boxes cut out of the printed music, music pasted from
/// other pages, and the visible ink. For pages shown outside the reader's
/// own view: thumbnails, previews, pickers and covers. Lay it over the
/// whole page.
///
/// Markings saved the old way are converted to [document]'s pages first
/// ([toPageSpace]) and show once that's done; until then they'd land in
/// the wrong place.
class PageMarkings extends StatefulWidget {
  const PageMarkings({
    required this.scoreId,
    required this.document,
    required this.page,
    this.paper = Paper.white,
    super.key,
  });

  final int scoreId;

  /// The open PDF: null draws the ink and cut boxes only, and leaves
  /// markings saved the old way hidden (both need the pages).
  final PdfDocument? document;
  final int page;

  /// The paper the page is on: cut-outs are painted in its color, and ink
  /// takes its text tone.
  final Paper paper;

  @override
  State<PageMarkings> createState() => _PageMarkingsState();
}

class _PageMarkingsState extends State<PageMarkings> {
  ScoreInk get _ink => ScoreInk.of(widget.scoreId);
  ScoreMarks get _marks => ScoreMarks.of(widget.scoreId);

  bool get _oldWay => _ink.sheetSpace || _marks.sheetSpace;

  @override
  void initState() {
    super.initState();
    _convert();
  }

  @override
  void didUpdateWidget(PageMarkings old) {
    super.didUpdateWidget(old);
    if (old.scoreId != widget.scoreId || old.document != widget.document) {
      _convert();
    }
  }

  void _convert() {
    final document = widget.document;
    if (!_oldWay || document == null) return;
    unawaited(
      toPageSpace(document, _ink, _marks).then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_oldWay) return const SizedBox.expand();
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          PastedMusicLayer(
            marks: _marks,
            document: widget.document,
            page: widget.page,
            paper: widget.paper.color,
          ),
          InkLayer(ink: _ink, page: widget.page, tone: widget.paper.inkTone),
        ],
      ),
    );
  }
}
