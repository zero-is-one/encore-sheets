import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/app_toast.dart';
import '../../report/problem_messages.dart';
import '../../share/share_score_pdfs.dart';

/// A row's ⋯ › Duplicate: a copy of [s] joins the library, named
/// "<title> copy". A toast says so if it fails, or, with [say], when it's
/// done: for where no list shows the copy.
Future<void> duplicateScoreOrToast(
  BuildContext context,
  Score s, {
  bool say = false,
}) async {
  final l10n = context.l10n;
  try {
    final made = await duplicateScore(s, title: l10n.scoreCopyTitle(s.title));
    if (say && context.mounted) {
      showAppToast(context, l10n.browseDuplicated(made.title));
    }
  } on Object catch (e, stack) {
    if (!context.mounted) return;
    showProblemToast(
      appOverlay(context),
      'duplicating a score',
      e,
      stack,
      l10n.browseDuplicateFailed,
    );
  }
}
