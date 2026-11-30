import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';
import 'reader_screen.dart';

/// Replaces the open reader with [score], read from [setlist] if given.
/// [continuing] marks a move to another piece of the same setlist (a page
/// turn past the end, or picking it from the setlist's running order): the
/// new reader keeps the controls hidden and briefly names the piece, so
/// nothing pops up over the music mid-performance. [perform] opens it in
/// performance mode.
void replaceReader(
  BuildContext context,
  Score score, {
  Setlist? setlist,
  bool continuing = false,
  bool perform = false,
}) {
  Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => ReaderScreen(
        score: score,
        setlist: setlist,
        continuing: continuing,
        perform: perform,
      ),
    ),
  );
}

/// 0-based position of [score] in [setlist] (-1 if it isn't in it).
int setlistIndex(Setlist setlist, Score score) =>
    setlist.scoreIds.indexOf(score.id);
