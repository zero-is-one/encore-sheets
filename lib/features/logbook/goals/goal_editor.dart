import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_models.dart';
import '../logbook_sample_data.dart';
import '../widgets/logbook_parts.dart';
import '../widgets/target_picker.dart';

/// The form under a goal's timeline: what it's about, how it's measured,
/// its term and the amount to reach.
class GoalEditor extends StatelessWidget {
  const GoalEditor({required this.goal, required this.onChanged, super.key});

  final Goal goal;
  final ValueChanged<Goal> onChanged;

  /// How far the − and + buttons move the target.
  int get _step => goal.measure == LogbookMeasure.views
      ? 1
      : switch (goal.term) {
          GoalTerm.day => 5,
          GoalTerm.week => 30,
          GoalTerm.month => 60,
          GoalTerm.allTime => 300,
        };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LogbookPanel(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: [
          _field(
            l10n.logbookGoalAbout,
            TargetPicker(
              label: goal.title(l10n),
              allLabel: l10n.logbookAllPractice,
              targets: logbookTargets(),
              onPicked: (t) => onChanged(
                goal.copyWith(
                  about: t == null
                      ? (subject: LogbookSubject.items, id: null, title: null)
                      : (subject: t.subject, id: t.id, title: t.title),
                ),
              ),
            ),
          ),
          _field(
            l10n.logbookGoalMeasure,
            LogbookChoice(
              options: [l10n.logbookTime, l10n.logbookViews],
              selected: goal.measure.index,
              onSelect: (i) {
                final m = LogbookMeasure.values[i];
                if (m == goal.measure) return;
                onChanged(
                  goal.copyWith(
                    measure: m,
                    target: m == LogbookMeasure.views ? 5 : 30,
                  ),
                );
              },
            ),
          ),
          _field(
            l10n.logbookGoalEvery,
            LogbookChoice(
              options: [
                l10n.logbookDay,
                l10n.logbookWeek,
                l10n.logbookMonth,
                l10n.logbookAllTime,
              ],
              selected: goal.term.index,
              onSelect: (i) =>
                  onChanged(goal.copyWith(term: GoalTerm.values[i])),
            ),
          ),
          _field(l10n.logbookGoalAtLeast, _stepper(l10n), last: true),
        ],
      ),
    );
  }

  Widget _field(String label, Widget control, {bool last = false}) {
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: EncoreColors.divider)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(fit: BoxFit.scaleDown, child: control),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepper(AppLocalizations l10n) {
    Widget button(IconData icon, int delta) => SoftButton(
      icon: icon,
      height: 36,
      radius: 10,
      horizontal: 12,
      onTap: () {
        final next = goal.target + delta;
        if (next >= _step) onChanged(goal.copyWith(target: next));
      },
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(TablerIcons.minus, -_step),
        SizedBox(
          width: 96,
          child: Text(
            goal.measure == LogbookMeasure.time
                ? formatMinutes(l10n, goal.target)
                : l10n.logbookViewCount(goal.target),
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w500,
            ),
          ),
        ),
        button(TablerIcons.plus, _step),
      ],
    );
  }
}
