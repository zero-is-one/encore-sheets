import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';
import 'reader_screen.dart';

/// Replaces the open reader with [score], read from [setlist] if given.
/// [continuing] marks a move to another piece of the same setlist (a page
/// turn past the end, or picking it from the setlist's running order): the
/// new reader keeps the controls hidden and briefly names the piece, so
/// nothing pops up over the music mid-performance. It also swaps in with
/// no route animation, so a setlist reads as one score; [page] (-1: the
/// last page), [direction] and [swiped] carry the turn into the new
/// reader (see [ReaderScreen]); [controls] keeps the controls showing.
/// [perform] opens it in performance mode.
void replaceReader(
  BuildContext context,
  Score score, {
  Setlist? setlist,
  bool continuing = false,
  bool perform = false,
  int? page,
  int direction = 0,
  bool swiped = false,
  bool controls = false,
}) {
  Widget reader(BuildContext _) => ReaderScreen(
    score: score,
    setlist: setlist,
    continuing: continuing,
    perform: perform,
    page: page,
    direction: direction,
    swiped: swiped,
    controls: controls,
  );
  Navigator.of(context).pushReplacement(
    continuing
        ? PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => reader(context),
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
          )
        : MaterialPageRoute<void>(builder: reader),
  );
}

/// 0-based position of [score] in [setlist] (-1 if it isn't in it).
int setlistIndex(Setlist setlist, Score score) =>
    setlist.scoreIds.indexOf(score.id);

/// Reads from [setlist], starting at its current score (the first one,
/// unless it is the setlist being played). Already reading it ([current]):
/// stays on the current score and runs [onSame]. Does nothing for an empty
/// setlist.
void openSetlist(
  BuildContext context,
  Setlist setlist, {
  required Setlist? current,
  required VoidCallback onSame,
}) {
  final scores = setlist.scores;
  if (scores.isEmpty) return;
  if (current?.id == setlist.id) {
    onSame();
    return;
  }
  final at = setlist.active
      ? (setlist.position - 1).clamp(0, scores.length - 1)
      : 0;
  replaceReader(context, scores[at], setlist: setlist);
}
