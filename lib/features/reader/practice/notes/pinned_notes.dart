import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/library.dart';
import '../../../../core/models/setlist.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../marks/score_marks.dart';
import '../../marks/setlist_notes.dart';
import 'setlist_notes_panel.dart';

/// The notes on the pinned Notes card, to read while playing: what the
/// setlist says about the open piece, then the open page's, then the whole
/// score's. They follow the page as it turns. On the piece's last page, the
/// setlist's notes about the piece that comes next join them.
class PinnedNotes extends StatelessWidget {
  const PinnedNotes({
    required this.marks,
    required this.page,
    required this.lastPage,
    this.setlist,
    this.slot = -1,
    this.next,
    super.key,
  });

  final ScoreMarks marks;

  /// The open page (0-based), and the second one of a spread ([lastPage],
  /// else the same).
  final int page;
  final int lastPage;

  /// The setlist being read, and the open piece's slot in it.
  final Setlist? setlist;
  final int slot;

  /// The piece that comes [next], once this one's last page shows.
  final ({String title, int slot})? next;

  @override
  Widget build(BuildContext context) {
    final setlist = this.setlist;
    final fromSetlist = setlist == null ? null : SetlistNotes.of(setlist);
    List<PracticeNote> about(int? slot) {
      if (setlist == null || fromSetlist == null || slot == null) {
        return const [];
      }
      final saved = Library.shared.setlistById(setlist.id) ?? setlist;
      final place = SetlistNotesPanel.placeIn(saved, setlist, slot);
      return place == null ? const [] : fromSetlist.at(place);
    }

    return ListenableBuilder(
      listenable: Listenable.merge([marks, fromSetlist]),
      builder: (context, _) {
        final l10n = context.l10n;
        final piece = about(slot);
        final here = [
          for (final n in marks.notes)
            if (n.page case final p? when p >= page && p <= lastPage) n,
        ];
        final score = [
          for (final n in marks.notes)
            if (n.page == null) n,
        ];
        final coming = about(next?.slot);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            for (final n in piece) _note(n),
            if (here.isEmpty && piece.isEmpty)
              _label(l10n.notesNoneHere(lastPage - page + 1)),
            for (final n in here) _note(n),
            if (score.isNotEmpty) _label(l10n.notesWholeScore),
            for (final n in score) _note(n),
            if (coming.isNotEmpty)
              _label(l10n.notesNext(next!.title), color: EncoreColors.setlist),
            for (final n in coming) _note(n),
          ],
        );
      },
    );
  }

  Widget _label(String text, {Color? color}) => Text(
    text,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.caption,
      color: color ?? EncoreColors.textMuted,
    ),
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
