import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';

/// Height of a row: the 26 px cover (3:4) and its padding.
const _rowHeight = 51.0;

/// Asks which score fills a placeholder ([note] is its reminder, e.g.
/// "Hymn TBC"). Returns the chosen score id, or null if dismissed.
///
/// Rows are built as they scroll into view, each with a plain cover (no
/// markings): the list holds the whole library.
Future<int?> pickPlaceholderScore(BuildContext context, {String note = ''}) =>
    showDialog<int>(
      context: context,
      barrierColor: EncoreColors.scrim,
      builder: (context) {
        final scores = Library.shared.visibleScores;
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380, maxHeight: 460),
            child: FrostedPanel(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    child: Text(
                      note.isEmpty
                          ? context.l10n.setlistChooseScore
                          : context.l10n.setlistChooseFor(note),
                      style: EncoreText.serif(size: TextSize.title),
                    ),
                  ),
                  // As tall as its rows, up to the room the dialog has.
                  Flexible(
                    child: SizedBox(
                      height: scores.length * _rowHeight,
                      child: ListView.builder(
                        itemCount: scores.length,
                        itemExtent: _rowHeight,
                        itemBuilder: (context, i) =>
                            _ScoreRow(score: scores[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({required this.score});

  final Score score;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: () => Navigator.of(context).pop(score.id),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          SizedBox(width: 26, child: ScoreCover(score: score)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              score.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: TextSize.callout),
            ),
          ),
          Text(
            score.composerSurname,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
        ],
      ),
    ),
  );
}
