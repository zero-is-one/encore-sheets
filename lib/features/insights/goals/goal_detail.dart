import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../insights_math.dart';
import '../insights_models.dart';
import '../widgets/insights_parts.dart';
import 'goal_editor.dart';
import 'goal_ring.dart';
import 'share_progress_card.dart';

/// One goal opened from the Goals list: a timeline of its results over the
/// past ninety days (newest on the right; tap one to share it), then the
/// form that edits it.
class GoalDetail extends StatefulWidget {
  const GoalDetail({
    required this.goal,
    required this.logs,
    required this.onChanged,
    required this.onDelete,
    required this.onBack,
    super.key,
  });

  final Goal goal;
  final List<DayLog> logs;
  final ValueChanged<Goal> onChanged;
  final VoidCallback onDelete;
  final VoidCallback onBack;

  @override
  State<GoalDetail> createState() => _GoalDetailState();
}

class _GoalDetailState extends State<GoalDetail> {
  /// The result being shared, if any.
  GoalResult? _sharing;

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final history = goalHistory(goal, widget.logs);
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          children: [
            InsightsSubHeader(
              back: 'Goals',
              title: goal.title,
              onBack: widget.onBack,
              trailing: [
                SoftButton(
                  icon: TablerIcons.trash,
                  height: 36,
                  radius: 10,
                  horizontal: 12,
                  onTap: widget.onDelete,
                ),
              ],
            ),
            const SizedBox(height: 16),
            InsightsPanel(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Results · tap one to share it',
                      style: EncoreText.sans(
                        size: 12,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _timeline(history),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GoalEditor(goal: goal, onChanged: widget.onChanged),
          ],
        ),
        if (_sharing case final r?)
          Positioned.fill(
            child: ShareProgressCard(
              goal: goal,
              result: r,
              onClose: () => setState(() => _sharing = null),
            ),
          ),
      ],
    );
  }

  Widget _timeline(List<GoalResult> history) {
    final goal = widget.goal;
    final small = goal.term == GoalTerm.day;
    return SizedBox(
      height: small ? 74 : 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: history.length,
        separatorBuilder: (_, _) => SizedBox(width: small ? 4 : 10),
        itemBuilder: (context, i) {
          final r = history[history.length - 1 - i];
          final f = goalFraction(goal, r.amount);
          final label = switch (goal.term) {
            GoalTerm.day => '${r.start.day}',
            GoalTerm.week => formatShortDay(r.start),
            GoalTerm.month => formatMonth(r.start).substring(0, 3),
            GoalTerm.allTime => 'So far',
          };
          return SizedBox(
            width: small ? 34 : 60,
            child: Tap(
              onTap: () => setState(() => _sharing = r),
              radius: 10,
              color: i == 0 ? EncoreColors.white(0.06) : Colors.transparent,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GoalRing(fraction: f, size: small ? 24 : 40),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    style: EncoreText.sans(
                      size: 10.5,
                      color: EncoreColors.white(i == 0 ? 0.85 : 0.45),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
