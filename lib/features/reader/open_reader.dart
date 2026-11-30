import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';
import 'reader_screen.dart';

/// Replaces the open reader with [score], read from [setlist] if given.
void replaceReader(BuildContext context, Score score, {Setlist? setlist}) {
  Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => ReaderScreen(score: score, setlist: setlist),
    ),
  );
}

/// 0-based position of [score] in [setlist] (-1 if it isn't in it).
int setlistIndex(Setlist setlist, Score score) =>
    setlist.scoreIds.indexOf(score.id);
