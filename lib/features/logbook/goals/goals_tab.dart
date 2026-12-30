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
import '../widgets/logbook_page.dart';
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

  /// The goal open for editing, if any: the one in the list itself, whose
  /// place there may change (an Undo puts a deleted one back).
  Goal? _open;

  @override
  Widget build(BuildContext context) {
    final open = _goals.indexWhere((g) => identical(g, _open));
    if (open >= 0) {
      return GoalDetail(
        goal: _goals[open],
        logs: widget.logs,
        onChanged: (g) => setState(() => _open = _goals[open] = g),
        onDelete: () {
          final goals = _goals;
          final goal = goals[open];
          setState(() {
            goals.removeAt(open);
            _open = null;
          });
          var undone = false;
          showUndoToast(context, context.l10n.logbookGoalDeleted, () {
            if (undone) return;
            undone = true;
            goals.insert(open.clamp(0, goals.length), goal);
            PracticeLog.shared.changed();
            if (mounted) super.setState(() {});
          });
        },
        onBack: () => setState(() => _open = null),
      );
    }
    const padding = EdgeInsets.fromLTRB(24, 20, 24, 32);
    if (LogbookScroll.isShared(context)) {
      return LogbookPage(
        padding: padding,
        children: [_grid(EdgeInsets.zero, scrolls: false)],
      );
    }
    return _grid(padding, scrolls: true);
  }

  Widget _grid(EdgeInsets padding, {required bool scrolls}) {
    return GridView(
      padding: padding,
      shrinkWrap: !scrolls,
      primary: scrolls ? null : false,
      physics: scrolls ? null : const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisExtent: 240,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      children: [
        for (final g in _goals)
          GoalCard(
            goal: g,
            history: goalHistory(g, widget.logs),
            onTap: () => setState(() => _open = g),
          ),
        _NewGoalTile(
          onTap: () => setState(() {
            // A copy: constants alike are one and the same goal.
            final goal = const Goal(
              target: 20,
              measure: LogbookMeasure.time,
              term: GoalTerm.day,
            ).copyWith();
            _goals.add(goal);
            _open = goal;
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
