import 'package:material_ui/material_ui.dart';

import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../reader/marks/bookmark_items.dart';
import '../reader/marks/score_marks.dart';
import 'score_package.dart';
import 'share_card.dart';

/// Shares [score] from a list (a row's ⋯ › Share) with the Share card, over
/// the list. No page of it is open, so it doesn't offer This page.
Future<void> shareScoreFromList(BuildContext context, Score score) => _showCard(
  context,
  (close) => ShareCard.score(score: score, onClose: close),
);

/// Shares [scores], selected in a list; one alone as [shareScoreFromList]
/// does.
Future<void> shareScores(BuildContext context, List<Score> scores) =>
    scores.length == 1
    ? shareScoreFromList(context, scores.single)
    : _showCard(
        context,
        (close) => ShareCard.scores(scores: scores, onClose: close),
      );

/// Shares the list of a library's [scores] as a spreadsheet, or just the
/// [filtered] ones when the list is narrowed to some.
Future<void> shareScoreList(
  BuildContext context,
  List<Score> scores, {
  List<Score>? filtered,
}) => _showCard(
  context,
  (close) =>
      ShareCard.library(scores: scores, filtered: filtered, onClose: close),
);

/// Shows the Share card made by [card] over a list. Locked, the card asks
/// for the passcode at Share, as in the reader.
Future<void> _showCard(
  BuildContext context,
  Widget Function(VoidCallback close) card,
) => showDialog<void>(
  context: context,
  // The card brings its own.
  barrierColor: Colors.transparent,
  useSafeArea: false,
  builder: (context) => Material(
    type: MaterialType.transparency,
    // Above the keyboard, for typing a page number.
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: card(() {
        // Not twice, when it was closed while the file was being made.
        if (ModalRoute.of(context)?.isCurrent ?? false) {
          Navigator.of(context).pop();
        }
      }),
    ),
  ),
);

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
