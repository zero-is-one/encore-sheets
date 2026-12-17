import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/settings/app_prefs.dart';
import '../report/problem_messages.dart';
import 'score_package.dart';
import 'share_export.dart';

/// Shares the PDFs of [scores] in one go through the system share sheet
/// (a score's ⋯ › Share, or Share with scores selected). A toast says why
/// when sharing is locked or fails.
Future<void> shareScorePdfs(BuildContext context, List<Score> scores) async {
  if (Restrictions.shared.locks(Restriction.importShare)) {
    return showAppToast(context, context.l10n.browseSharingLocked);
  }
  final names = pdfNames([for (final s in scores) s.title]);
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final (i, s) in scores.indexed)
            XFile.fromData(
              await scorePdfBytes(s),
              name: names[i],
              mimeType: 'application/pdf',
            ),
        ],
        fileNameOverrides: names,
      ),
    );
  } on Object catch (e, stack) {
    if (context.mounted) {
      showProblemToast(
        appOverlay(context),
        'sharing scores',
        e,
        stack,
        context.l10n.browseShareFailed,
      );
    }
  }
}

/// A PDF file name for each of [titles], no two the same: shared together,
/// one would replace the other.
List<String> pdfNames(List<String> titles) {
  final used = <String>{};
  return [for (final t in titles) _pdfName(safeFileName(t), used)];
}

String _pdfName(String base, Set<String> used) {
  var name = base;
  for (var n = 2; !used.add(name.toLowerCase()); n++) {
    name = '$base ($n)';
  }
  return '$name.pdf';
}

/// Makes a copy of [s] called [title]: its PDF, details, ink, marks and
/// notes, in the same libraries. Setlists keep the original. Returns the copy.
Future<Score> duplicateScore(Score s, {required String title}) async {
  final [made, ...] = await importPackage(await scorePackage(s, notes: true));
  final copy = made.copyWith(
    title: title,
    // A package leaves them out (they're another library's to anyone else).
    categories: s.categories,
    // In no library: where a new score goes, as the import put it.
    libraries: s.libraries.isEmpty ? null : s.libraries,
  );
  Library.shared.update(copy);
  return copy;
}
