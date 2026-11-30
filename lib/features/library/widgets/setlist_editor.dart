import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';

/// Running order of a setlist: numbered rows with drag handles, status
/// badges and remove buttons, plus an "Add scores" row.
class SetlistEditor extends StatelessWidget {
  const SetlistEditor({
    required this.setlist,
    required this.onAddScores,
    super.key,
  });

  final Setlist setlist;
  final VoidCallback onAddScores;

  @override
  Widget build(BuildContext context) {
    final scores = setlist.scores;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: EncoreColors.row,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < scores.length; i++) ...[
            if (i > 0) Divider(height: 1, color: EncoreColors.white(0.06)),
            _Row(setlist: setlist, score: scores[i], index: i),
          ],
          Divider(height: 1, color: EncoreColors.white(0.06)),
          Tap(
            onTap: onAddScores,
            radius: 0,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(62, 14, 16, 14),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 40,
                    child: DashedBox(
                      radius: 8,
                      color: EncoreColors.white(0.25),
                      child: Center(
                        child: Fa(
                          FontAwesomeIcons.plus,
                          size: 13,
                          color: EncoreColors.white(0.7),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Add scores to this setlist',
                    style: EncoreText.sans(
                      size: 13.5,
                      weight: FontWeight.w500,
                      color: EncoreColors.white(0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.setlist, required this.score, required this.index});

  final Setlist setlist;
  final Score score;
  final int index;

  @override
  Widget build(BuildContext context) {
    final played = setlist.active && index < setlist.position - 1;
    final now = setlist.active && index == setlist.position - 1;
    final wide = MediaQuery.sizeOf(context).width >= 640;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 16, 10),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            height: 44,
            child: Center(
              child: Fa(
                FontAwesomeIcons.gripVertical,
                size: 14,
                color: EncoreColors.white(0.35),
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 24,
            child: Text(
              '${index + 1}',
              textAlign: TextAlign.center,
              style: EncoreText.serif(
                size: 18,
                weight: FontWeight.w500,
                color: now ? EncoreColors.amber : EncoreColors.white(0.4),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Opacity(
            opacity: played ? 0.5 : 1,
            child: SizedBox(
              width: 40,
              child: ScoreCover(score: score, shadow: false),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  score.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 14,
                    weight: FontWeight.w600,
                    color: played ? EncoreColors.white(0.55) : Colors.white,
                  ),
                ),
                Text(
                  '${score.composer} · ${score.subtitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.5),
                  ),
                ),
              ],
            ),
          ),
          if (wide && (now || played))
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              margin: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                color: now ? EncoreColors.amber : EncoreColors.white(0.07),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Fa(
                    now ? FontAwesomeIcons.play : FontAwesomeIcons.check,
                    size: 8,
                    color: now ? EncoreColors.ink : EncoreColors.white(0.55),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    now ? 'UP NOW' : 'Played',
                    style: EncoreText.sans(
                      size: 10,
                      weight: now ? FontWeight.w700 : FontWeight.w600,
                      color: now ? EncoreColors.ink : EncoreColors.white(0.55),
                    ),
                  ),
                ],
              ),
            ),
          if (wide)
            SizedBox(
              width: 98,
              child: Text(
                '${score.pages} pp · ${score.minutes} min',
                textAlign: TextAlign.right,
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ),
          const SizedBox(width: 12),
          RoundIconButton(
            icon: FontAwesomeIcons.xmark,
            size: 36,
            iconSize: 14,
            background: Colors.transparent,
            foreground: EncoreColors.white(0.45),
            onTap: () {},
          ),
        ],
      ),
    );
  }
}
