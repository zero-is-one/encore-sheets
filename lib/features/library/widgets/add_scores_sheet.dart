import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';

/// Right-hand sheet for picking scores to add to a setlist.
class AddScoresSheet extends StatelessWidget {
  const AddScoresSheet({
    required this.setlist,
    required this.onClose,
    super.key,
  });

  final Setlist setlist;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scores = [...sampleScores]
      ..sort((a, b) => a.title.compareTo(b.title));
    return Container(
      width: 460,
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: Border(left: BorderSide(color: EncoreColors.white(0.1))),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 40)],
      ),
      child: SafeArea(
        left: false,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: EncoreColors.white(0.06)),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ADD SCORES',
                              style: EncoreText.label(
                                color: EncoreColors.amber,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              setlist.name,
                              style: EncoreText.serif(size: 22),
                            ),
                          ],
                        ),
                      ),
                      RoundIconButton(
                        icon: FontAwesomeIcons.xmark,
                        size: 40,
                        iconSize: 14,
                        background: EncoreColors.white(0.08),
                        onTap: onClose,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: EncoreColors.white(0.07),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: EncoreColors.white(0.1)),
                    ),
                    child: Row(
                      children: [
                        Fa(
                          FontAwesomeIcons.magnifyingGlass,
                          size: 13,
                          color: EncoreColors.white(0.4),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Find a score or composer…',
                          style: EncoreText.sans(
                            size: 14,
                            color: EncoreColors.white(0.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                children: [
                  for (final s in scores)
                    _Option(
                      score: s,
                      position: setlist.scoreIds.indexOf(s.id) + 1,
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: EncoreColors.white(0.06)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text:
                            '${setlist.scoreIds.length} scores · ${setlist.minutes} min',
                        style: EncoreText.sans(
                          size: 12.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  AmberButton(
                    label: 'Done',
                    height: 44,
                    radius: 12,
                    fontSize: 14,
                    horizontal: 24,
                    onTap: onClose,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.score, required this.position});

  final Score score;
  final int position;

  @override
  Widget build(BuildContext context) {
    final added = position > 0;
    return Tap(
      onTap: () {},
      color: added
          ? EncoreColors.amber.withValues(alpha: 0.07)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            SizedBox(width: 36, child: ScoreCover(score: score, shadow: false)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    score.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: 13.5, weight: FontWeight.w500),
                  ),
                  Text(
                    '${score.composer} · ${score.pages} pp · ${score.minutes} min',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: 11.5,
                      color: EncoreColors.white(0.5),
                    ),
                  ),
                ],
              ),
            ),
            if (added)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  '#$position',
                  style: EncoreText.sans(
                    size: 10.5,
                    weight: FontWeight.w600,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: added ? EncoreColors.amber : Colors.transparent,
                border: added
                    ? null
                    : Border.all(color: EncoreColors.white(0.25)),
              ),
              child: Center(
                child: Fa(
                  added ? FontAwesomeIcons.check : FontAwesomeIcons.plus,
                  size: 11,
                  color: added ? EncoreColors.ink : EncoreColors.white(0.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
