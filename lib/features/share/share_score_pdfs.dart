import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/system_share.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/marks/bookmark_items.dart';
import '../reader/marks/score_marks.dart';
import '../reader/settings/pages/ask_passcode.dart';
import '../reader/settings/restrictions.dart';
import '../report/problem_messages.dart';
import 'score_package.dart';
import 'share_card.dart';
import 'share_export.dart';
import 'share_formats.dart';

/// Shares [score] from a list (a row's ⋯ › Share): the Share card, over the
/// list, on Clean PDF. No page of it is open, so it doesn't offer This page.
/// Locked, the card asks for the passcode at Share, as in the reader.
Future<void> shareScoreFromList(BuildContext context, Score score) async {
  final l10n = context.l10n;
  final overlay = appOverlay(context);
  await showDialog<void>(
    context: context,
    // The card brings its own.
    barrierColor: Colors.transparent,
    builder: (context) => Material(
      type: MaterialType.transparency,
      // Above the keyboard, for typing a page number.
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ShareCard.score(
          score: score,
          format: ShareFormat.cleanPdf,
          onClose: () {
            // Not twice, when it was closed while the file was being made.
            if (ModalRoute.of(context)?.isCurrent ?? false) {
              Navigator.of(context).pop();
            }
          },
          onToast: (message) => showAppToast(context, message),
          onFailed: (e, stack) => showProblemToast(
            overlay,
            'sharing a score',
            e,
            stack,
            l10n.browseShareFailed,
          ),
        ),
      ),
    ),
  );
}

/// Shares the PDFs of [scores] in one go through the system share sheet
/// (Share with several scores selected; one alone gets the Share card).
/// Locked, it asks for the passcode each time. A toast says when it fails.
Future<void> shareScorePdfs(BuildContext context, List<Score> scores) async {
  if (scores.length == 1) return shareScoreFromList(context, scores.single);
  if (!await askPasscode(context, LockedTool.share) || !context.mounted) {
    return;
  }
  final names = pdfNames([for (final s in scores) s.title]);
  try {
    await systemShare(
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
/// notes, and those of the pieces made from its bookmarks, in the same
/// libraries. Setlists keep the original. Returns the copy.
Future<Score> duplicateScore(Score s, {required String title}) async {
  final originals = [...ScoreMarks.of(s.id).bookmarks];
  final library = Library.shared;
  final [made, ...] = await importPackage(
    await scorePackage(s, notes: true),
    library: library,
  );
  // As the library has it now: its ink came after [made].
  final copy = Library.shared
      .byId(made.id)
      .copyWith(
        title: title,
        // A package leaves them out (they're another library's to anyone else).
        categories: s.categories,
        // In no library: where a new score goes, as the import put it.
        libraries: s.libraries.isEmpty ? null : s.libraries,
      );
  // The piece each of its own was copied from, by their bookmarks.
  final from = {
    for (final (i, b) in ScoreMarks.of(copy.id).bookmarks.indexed)
      if (b.item.isNotEmpty && i < originals.length)
        b.item: liveItemOf(originals[i]),
  };
  Library.shared.updateAll([
    copy,
    // The pieces made from its bookmarks go where it goes.
    for (final i in Library.shared.itemsOf(copy))
      i.copyWith(
        libraries: s.libraries.isEmpty ? null : s.libraries,
        categories: from[i.uid]?.categories,
      ),
  ]);
  return copy;
}
