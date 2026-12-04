import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/widgets/app_toast.dart';

/// Moves the scores [ids] to the Trash at once, with an Undo toast that
/// brings them back.
void trashScoresWithUndo(BuildContext context, Iterable<int> ids) {
  final list = ids.toList();
  if (list.isEmpty) return;
  final library = Library.shared;
  library.trashScores(list);
  showUndoToast(context, context.l10n.browseMovedToTrash(list.length), () {
    for (final id in list) {
      if (library.isTrashed(id)) library.recover(id);
    }
  });
}

/// Deletes the setlists [ids] at once, with an Undo toast that puts them
/// back.
void deleteSetlistsWithUndo(BuildContext context, Iterable<String> ids) {
  final library = Library.shared;
  final deleted = library.deleteSetlists(ids.toSet());
  final n = deleted.setlists.length;
  if (n == 0) return;
  showUndoToast(
    context,
    context.l10n.setlistsDeleted(n),
    () => library.restoreSetlists(deleted),
  );
}
