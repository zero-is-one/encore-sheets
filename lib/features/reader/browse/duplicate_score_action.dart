import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../report/problem_messages.dart';
import '../../share/share_score_pdfs.dart';

/// A row's ⋯ › Duplicate: a copy of [s] joins the library, named
/// "<title> copy". A toast says so if it fails.
Future<void> duplicateScoreOrToast(BuildContext context, Score s) async {
  final l10n = context.l10n;
  try {
    await duplicateScore(s, title: l10n.scoreCopyTitle(s.title));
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
