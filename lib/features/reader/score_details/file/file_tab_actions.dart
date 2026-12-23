import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/earlier_versions.dart';
import '../../../../core/models/score.dart';
import '../../../pages/page_editor_actions.dart';
import '../../../report/problem_messages.dart';
import '../../../trash/earlier_version_actions.dart';
import '../../../trash/in_trash_toast.dart';
import 'replace_pdf.dart';

/// What the File tab opens elsewhere in the reader. Each null one has no
/// button.
class FileTabActions {
  const FileTabActions({
    this.onShare,
    this.onRearrange,
    this.onCrop,
    this.onOpenScore,
    this.guard,
  });

  final VoidCallback? onShare;

  /// Rearranges the PDF's pages: the whole book's for a piece inside one.
  final VoidCallback? onRearrange;
  final VoidCallback? onCrop;

  /// Opens another score: the book a piece is in, or one made from an
  /// earlier version.
  final ValueChanged<Score>? onOpenScore;

  /// Runs what changes the pages, after the passcode if they're locked.
  final void Function(VoidCallback change)? guard;
}

/// Why a chosen file can't be the score's PDF.
String unreadableText(AppLocalizations l10n, UnreadablePdf e) =>
    e.locked ? l10n.fileReplaceLocked : l10n.importProblemUnreadable;

/// Undo on the toast after Restore: puts back [replaced], in its turn.
/// (The tab may have closed since.)
Future<void> undoRestore(
  EarlierVersion replaced,
  OverlayState? overlay,
  AppLocalizations l10n,
) async {
  try {
    final undone = await withPagesInHand(
      replaced,
      () => restoreEarlierVersion(replaced),
    );
    if (!undone && overlay != null) sayScoreDeleted(overlay, replaced);
  } on Object catch (e, stack) {
    showProblemToast(
      overlay,
      'undoing a restore',
      e,
      stack,
      l10n.trashVersionFailed,
    );
  }
}
