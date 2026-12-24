import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../library/empty_library_screen.dart';
import '../open_reader.dart';
import '../reader_models.dart';

/// Leaves the open score for the library: another score's reader (not
/// [from]'s), with the Scores list open, or the first-import screen when
/// there's none.
void leaveForLibrary(BuildContext context, {Score? from}) {
  final library = Library.shared;
  bool other(Score s) => s.id != from?.id && !library.isTrashed(s.id);
  final next =
      library.visibleScores.where(other).firstOrNull ??
      library.scores.where(other).firstOrNull;
  if (next != null) {
    replaceReader(context, next, instant: true, pop: ReaderPop.scores);
    return;
  }
  Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(builder: (_) => const EmptyLibraryScreen()),
  );
}
