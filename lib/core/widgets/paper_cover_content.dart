import 'package:material_ui/material_ui.dart';

import '../sample_data/sample_library.dart';
import '../theme/encore_theme.dart';
import 'score_cover.dart';

/// Cover content for [CoverStyle.paper]: an engraved first page with a title,
/// composer and empty staves.
class PaperCoverContent extends StatelessWidget {
  const PaperCoverContent({
    required this.score,
    required this.color,
    super.key,
  });

  final Score score;
  final Color color;

  static const double em = ScoreCover.em;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(1.1 * em, 3.4 * em, 1.1 * em, 1 * em),
      child: Column(
        children: [
          Text(
            score.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: EncoreText.serif(
              size: 1.15 * em,
              height: 1.12,
              color: color,
            ),
          ),
          const SizedBox(height: 0.5 * em),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              score.composer,
              style: EncoreText.serif(
                size: 0.55 * em,
                weight: FontWeight.w500,
                style: FontStyle.italic,
                color: color,
              ),
            ),
          ),
          for (var i = 0; i < 6; i++) ...[
            const SizedBox(height: 1.15 * em),
            const StaffLines(),
          ],
        ],
      ),
    );
  }
}

/// One five-line staff, drawn as hairlines.
class StaffLines extends StatelessWidget {
  const StaffLines({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1.55 * ScoreCover.em,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < 5; i++)
            Container(height: 1, color: const Color(0x998A8A8A)),
        ],
      ),
    );
  }
}
