import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../insights_models.dart';
import '../insights_sample_data.dart';
import '../widgets/insights_parts.dart';
import '../widgets/target_picker.dart';

/// The form under a goal's timeline: what it's about, how it's measured,
/// its term and the amount to reach.
class GoalEditor extends StatelessWidget {
  const GoalEditor({required this.goal, required this.onChanged, super.key});

  final Goal goal;
  final ValueChanged<Goal> onChanged;

  /// How far the − and + buttons move the target.
  int get _step => goal.measure == InsightsMeasure.views
      ? 1
      : switch (goal.term) {
          GoalTerm.day => 5,
          GoalTerm.week => 30,
          GoalTerm.month => 60,
          GoalTerm.allTime => 300,
        };

  @override
  Widget build(BuildContext context) {
    return InsightsPanel(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: [
          _field(
            'About',
            TargetPicker(
              label: goal.title,
              allLabel: 'All practice',
              targets: insightsTargets(),
              onPicked: (t) => onChanged(
                goal.copyWith(
                  about: t == null
                      ? (subject: InsightsSubject.items, id: null, title: null)
                      : (subject: t.subject, id: t.id, title: t.title),
                ),
              ),
            ),
          ),
          _field(
            'Measure',
            InsightsChoice(
              options: const ['Time', 'Views'],
              selected: goal.measure.index,
              onSelect: (i) {
                final m = InsightsMeasure.values[i];
                if (m == goal.measure) return;
                onChanged(
                  goal.copyWith(
                    measure: m,
                    target: m == InsightsMeasure.views ? 5 : 30,
                  ),
                );
              },
            ),
          ),
          _field(
            'Every',
            InsightsChoice(
              options: const ['Day', 'Week', 'Month', 'All time'],
              selected: goal.term.index,
              onSelect: (i) =>
                  onChanged(goal.copyWith(term: GoalTerm.values[i])),
            ),
          ),
          _field('At least', _stepper(), last: true),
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
            : Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: EncoreText.sans(
                size: 13.5,
                color: EncoreColors.white(0.6),
              ),
            ),
          ),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(fit: BoxFit.scaleDown, child: control),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepper() {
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
            goal.measure == InsightsMeasure.time
                ? formatMinutes(goal.target)
                : '${goal.target} views',
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 15, weight: FontWeight.w500),
          ),
        ),
        button(TablerIcons.plus, _step),
      ],
    );
  }
}
