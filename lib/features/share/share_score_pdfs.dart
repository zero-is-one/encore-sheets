import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/friendly_error.dart';
import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/settings/app_prefs.dart';
import 'score_package.dart';

/// Shares the PDFs of [scores] in one go through the system share sheet
/// (a score's ⋯ › Share, or Share with scores selected). A toast says why
/// when sharing is locked or fails.
Future<void> shareScorePdfs(BuildContext context, List<Score> scores) async {
  if (Restrictions.shared.locks(Restriction.importShare)) {
    return showAppToast(context, context.l10n.browseSharingLocked);
  }
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final s in scores)
            XFile.fromData(
              await scorePdfBytes(s),
              name: '${s.title}.pdf',
              mimeType: 'application/pdf',
            ),
        ],
        fileNameOverrides: [for (final s in scores) '${s.title}.pdf'],
      ),
    );
  } on Object catch (e) {
    if (context.mounted) {
      showAppToast(
        context,
        context.l10n.browseShareFailed(friendlyError(context.l10n, e)),
      );
    }
  }
}

/// Makes a copy of [s] called [title]: its PDF, details, ink, marks and
/// notes, in the same libraries. Setlists keep the original. Returns the copy.
Future<Score> duplicateScore(Score s, {required String title}) async {
  final [made, ...] = await importPackage(await scorePackage(s, notes: true));
  final copy = made.copyWith(
    title: title,
    // In no library: where a new score goes, as the import put it.
    libraries: s.libraries.isEmpty ? null : s.libraries,
  );
  Library.shared.update(copy);
  return copy;
}
