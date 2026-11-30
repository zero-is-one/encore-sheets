import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../insights_math.dart';
import '../insights_models.dart';
import 'goal_ring.dart';

/// A goal in the Goals list: the current term's progress as a large ring
/// and, for goals with a term, last term's result as a small ring in the
/// lower left.
class GoalCard extends StatelessWidget {
  const GoalCard({
    required this.goal,
    required this.history,
    required this.onTap,
    super.key,
  });

  final Goal goal;
  final List<GoalResult> history;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = history.isEmpty ? 0 : history.last.amount;
    final previous = goal.term == GoalTerm.allTime || history.length < 2
        ? null
        : history[history.length - 2].amount;
    final fraction = goalFraction(goal, now);
    return Tap(
      onTap: onTap,
      radius: 16,
      color: EncoreColors.ink,
      border: Border.all(color: EncoreColors.white(0.06)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppIcon(
                  goal.targetId == null
                      ? TablerIcons.target_arrow
                      : goal.subject == InsightsSubject.items
                      ? TablerIcons.music
                      : TablerIcons.playlist,
                  size: 13,
                  color: EncoreColors.white(0.5),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    goal.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: 14, weight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 21, top: 2),
              child: Text(
                goal.summary,
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Stack(
                children: [
                  Center(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final size = c.biggest.shortestSide.clamp(60.0, 120.0);
                        return GoalRing(
                          fraction: fraction,
                          size: size,
                          child: _centre(now, fraction, size),
                        );
                      },
                    ),
                  ),
                  if (previous != null)
                    Positioned(left: 0, bottom: 0, child: _previous(previous)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _centre(int now, double fraction, double size) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '${(fraction * 100).round()}%',
        style: EncoreText.serif(size: size / 5),
      ),
      Text(
        formatAmount(now, goal.measure),
        style: EncoreText.sans(size: size / 11, color: EncoreColors.white(0.5)),
      ),
    ],
  );

  Widget _previous(int amount) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      GoalRing(fraction: goalFraction(goal, amount), size: 30, stroke: 3),
      const SizedBox(height: 4),
      Text(
        goal.term.previous,
        style: EncoreText.sans(size: 10.5, color: EncoreColors.white(0.45)),
      ),
    ],
  );
}
