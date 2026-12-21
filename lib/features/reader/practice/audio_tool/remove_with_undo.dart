import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/app_toast.dart';
import '../score_audio.dart';

/// Takes [s] off the score, as the track or take menu's Remove from this
/// score does. A take says so with Undo, and its file is deleted only once
/// that toast has gone for sure.
void removeWithUndo(BuildContext context, ScoreAudio audio, AudioSource s) {
  final l10n = context.l10n;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final undo = audio.removeFromScore(
    s,
    undoFor: undoToastDuration + const Duration(seconds: 1),
  );
  if (undo == null || overlay == null) return;
  showActionToastIn(
    overlay,
    l10n.audioTakeDeleted(s.name),
    action: l10n.commonUndo,
    onAction: undo,
  );
}
