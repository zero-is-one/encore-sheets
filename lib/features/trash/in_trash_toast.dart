import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/earlier_versions.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/marks/bookmark_items.dart';

/// Says that [score] is in the Trash, so it can't be changed, with Recover.
void showInTrashToast(OverlayState overlay, Score score) {
  final l10n = overlay.context.l10n;
  showActionToastIn(
    overlay,
    l10n.scoreInTrash,
    action: l10n.trashRecover,
    onAction: () => recoverScore(score.id),
  );
}

/// Undo found the score of [v] deleted: says so. [v] stays in the Trash.
void sayScoreDeleted(OverlayState overlay, EarlierVersion v) {
  final score = Library.shared.scoreByUid(v.uid);
  if (score == null) {
    return showAppToastIn(overlay, overlay.context.l10n.trashVersionScoreGone);
  }
  showInTrashToast(overlay, score);
}
