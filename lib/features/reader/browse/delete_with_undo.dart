import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/widgets/app_toast.dart';
import '../../trash/trash.dart';
import '../marks/bookmark_items.dart';

/// Moves the scores [ids] to the Trash at once, with a toast to undo that
/// or open the Trash. Not [openTrash] where there's no reader to show it.
/// [onUndo] puts back what else went with them, and [until] takes the toast
/// away once that can't be done ([ToastStale]).
void trashScoresWithUndo(
  BuildContext context,
  Iterable<int> ids, {
  bool openTrash = true,
  VoidCallback? onUndo,
  ToastStale? until,
}) {
  final list = ids.toList();
  if (list.isEmpty) return;
  final library = Library.shared;
  // Undo brings a book back before its pieces: with it come those it was
  // deleted with, but a piece brings back only the book.
  final (pieces, books) = (<int>[], <int>[]);
  for (final id in list) {
    (library.liveScore(id)?.isItem ?? false ? pieces : books).add(id);
  }
  library.trashScores(list);
  _toast(
    context,
    context.l10n.browseMovedToTrash(list.length),
    () {
      for (final id in books.followedBy(pieces)) {
        if (library.isTrashed(id)) recoverScore(id);
      }
      onUndo?.call();
    },
    openTrash: openTrash,
    until: until,
  );
}

/// Moves the setlists [ids] to the Trash at once, with a toast to undo that
/// or open the Trash.
void deleteSetlistsWithUndo(BuildContext context, Iterable<String> ids) {
  final library = Library.shared;
  final deleted = library.deleteSetlists(ids);
  final n = deleted.setlists.length;
  if (n == 0) return;
  _toast(
    context,
    context.l10n.setlistsMovedToTrash(n),
    () => library.restoreSetlists(deleted),
  );
}

void _toast(
  BuildContext context,
  String message,
  VoidCallback onUndo, {
  bool openTrash = true,
  ToastStale? until,
}) => showUndoToast(
  context,
  message,
  onUndo,
  until: until,
  more: openTrash
      ? (label: context.l10n.trashOpen, onTap: () => Trash.openAsked.value++)
      : null,
);
