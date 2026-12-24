import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../marks/score_marks.dart';

/// The notes on the pinned Notes card: the open page's, then the whole
/// score's, to read while playing. They follow the page as it turns.
class PinnedNotes extends StatelessWidget {
  const PinnedNotes({
    required this.marks,
    required this.page,
    required this.lastPage,
    super.key,
  });

  final ScoreMarks marks;

  /// The open page (0-based), and the second one of a spread ([lastPage],
  /// else the same).
  final int page;
  final int lastPage;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: marks,
    builder: (context, _) {
      final l10n = context.l10n;
      final here = [
        for (final n in marks.notes)
          if (n.page case final p? when p >= page && p <= lastPage) n,
      ];
      final score = [
        for (final n in marks.notes)
          if (n.page == null) n,
      ];
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          if (here.isEmpty)
            Text(
              l10n.notesNoneHere(lastPage - page + 1),
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textMuted,
              ),
            ),
          for (final n in here) _note(n),
          if (score.isNotEmpty)
            Text(
              l10n.notesWholeScore,
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textMuted,
              ),
            ),
          for (final n in score) _note(n),
        ],
      );
    },
  );

  Widget _note(PracticeNote note) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: note.color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      note.text,
      style: EncoreText.sans(
        size: TextSize.callout,
        color: EncoreColors.ink,
        height: 1.35,
      ),
    ),
  );
}
