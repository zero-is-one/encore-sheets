import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import '../practice_log.dart';
import 'goal_card.dart';
import 'goal_detail.dart';

/// Practice goals as a grid of progress rings. Tapping one opens it to edit
/// it and see its results over the past ninety days; the last tile adds a
/// goal. Changes last until Logbook is closed.
class GoalsTab extends StatefulWidget {
  const GoalsTab({required this.logs, super.key});

  final List<DayLog> logs;

  @override
  State<GoalsTab> createState() => _GoalsTabState();
}

class _GoalsTabState extends State<GoalsTab> {
  final _goals = PracticeLog.shared.goals;

  /// Every change to the goals is saved.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    PracticeLog.shared.changed();
  }

  /// The goal open for editing, if any.
  int? _open;

  @override
  Widget build(BuildContext context) {
    final open = _open;
    if (open != null) {
      return GoalDetail(
        goal: _goals[open],
        logs: widget.logs,
        onChanged: (g) => setState(() => _goals[open] = g),
        onDelete: () {
          final goals = _goals;
          final goal = goals[open];
          setState(() {
            goals.removeAt(open);
            _open = null;
          });
          showUndoToast(context, context.l10n.logbookGoalDeleted, () {
            if (goals.contains(goal)) return;
            goals.insert(open.clamp(0, goals.length), goal);
            PracticeLog.shared.changed();
            if (mounted) super.setState(() {});
          });
        },
        onBack: () => setState(() => _open = null),
      );
    }
    return GridView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisExtent: 240,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      children: [
        for (final (i, g) in _goals.indexed)
          GoalCard(
            goal: g,
            history: goalHistory(g, widget.logs),
            onTap: () => setState(() => _open = i),
          ),
        _NewGoalTile(
          onTap: () => setState(() {
            _goals.add(
              const Goal(
                target: 20,
                measure: LogbookMeasure.time,
                term: GoalTerm.day,
              ),
            );
            _open = _goals.length - 1;
          }),
        ),
      ],
    );
  }
}

class _NewGoalTile extends StatelessWidget {
  const _NewGoalTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 16,
    child: DashedBox(
      radius: 16,
      color: EncoreColors.fillStrong,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              TablerIcons.plus,
              size: 18,
              color: EncoreColors.textTertiary,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.logbookNewGoal,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w500,
                color: EncoreColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
