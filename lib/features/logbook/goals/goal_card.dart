import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import 'goal_ring.dart';

/// A goal in the Goals list: the current term's progress as a large ring
/// and, for goals with a term, last term's result as a small ring: in the
/// lower left, or beside its text under the large one where the card is
/// too narrow for both.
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

  /// Narrower than this, the ring in the corner would touch the large one.
  static const _cornerFrom = 164.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = history.isEmpty ? 0 : history.last.amount;
    final previous = goal.term == GoalTerm.allTime || history.length < 2
        ? null
        : history[history.length - 2].amount;
    final fraction = goalFraction(goal, now);
    return Tap(
      onTap: onTap,
      radius: 16,
      color: EncoreColors.ink,
      border: Border.all(color: EncoreColors.divider),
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
                      : goal.subject == LogbookSubject.items
                      ? TablerIcons.music
                      : TablerIcons.playlist,
                  size: 13,
                  color: EncoreColors.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    goal.title(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 21, top: 2),
              child: Text(
                goal.summary(l10n),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) => c.maxWidth < _cornerFrom
                    ? Column(
                        children: [
                          Expanded(child: _ring(l10n, now, fraction)),
                          if (previous != null) ...[
                            const SizedBox(height: 10),
                            _previousRow(l10n, previous),
                          ],
                        ],
                      )
                    : Stack(
                        children: [
                          _ring(l10n, now, fraction),
                          if (previous != null)
                            PositionedDirectional(
                              start: 0,
                              bottom: 0,
                              child: _previous(l10n, previous),
                            ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ring(AppLocalizations l10n, int now, double fraction) => Center(
    child: LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest.shortestSide.clamp(60.0, 120.0);
        return GoalRing(
          fraction: fraction,
          size: size,
          child: _centre(l10n, now, fraction, size),
        );
      },
    ),
  );

  Widget _centre(
    AppLocalizations l10n,
    int now,
    double fraction,
    double size,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        NumberFormat.percentPattern(l10n.localeName).format(fraction),
        style: EncoreText.serif(size: size / 5),
      ),
      Text(
        formatAmount(l10n, now, goal.measure),
        style: EncoreText.sans(size: size / 11, color: EncoreColors.textMuted),
      ),
    ],
  );

  Widget _previous(AppLocalizations l10n, int amount) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      GoalRing(fraction: goalFraction(goal, amount), size: 30, stroke: 3),
      const SizedBox(height: 4),
      _previousName(l10n),
    ],
  );

  Widget _previousRow(AppLocalizations l10n, int amount) => Row(
    spacing: 8,
    children: [
      GoalRing(fraction: goalFraction(goal, amount), size: 24, stroke: 3),
      Expanded(child: _previousName(l10n)),
    ],
  );

  Widget _previousName(AppLocalizations l10n) => Text(
    goal.term.previous(l10n),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.caption,
      color: EncoreColors.textMuted,
    ),
  );
}
