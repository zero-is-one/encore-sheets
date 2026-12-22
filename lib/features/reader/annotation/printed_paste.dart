import 'dart:ui';

import '../marks/score_marks.dart';
import 'ink/ink_model.dart';

/// Pastes printed music [p] in [marks], as a step of [ink]'s undo: the
/// paste and the cut it's from (if it was cut) go and come back together,
/// in turn with the ink drawn before and after it.
void pasteWithUndo(ScoreInk ink, ScoreMarks marks, PastedMusic p) {
  final cut = marks.pastePrinted(p);
  // It is drawn at the page's scale, by its source page's shape.
  final height = p.rect.height * ink.aspectOn(p.page) / ink.aspectOn(p.from);
  // Sync may have the marks read again since: whichever are in use then.
  final id = marks.id;
  ink.addStep((
    page: p.page,
    spot: p.at & Size(p.rect.width, height),
    undo: () => ScoreMarks.of(id).takeBackPaste(p, cut),
    redo: () => ScoreMarks.of(id).pasteAgain(p, cut),
  ));
}
