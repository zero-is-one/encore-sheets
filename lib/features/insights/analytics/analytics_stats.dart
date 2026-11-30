import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../insights_models.dart';

/// Three figures over the charted days: the total, how many days had any
/// playing, and the average on those days.
class AnalyticsStats extends StatelessWidget {
  const AnalyticsStats({
    required this.values,
    required this.measure,
    super.key,
  });

  final List<int> values;
  final InsightsMeasure measure;

  @override
  Widget build(BuildContext context) {
    final total = values.fold(0, (a, b) => a + b);
    final active = values.where((v) => v > 0).length;
    final average = active == 0 ? 0 : (total / active).round();
    final time = measure == InsightsMeasure.time;
    return Row(
      spacing: 12,
      children: [
        _Stat(
          label: time ? 'Total time' : 'Total views',
          value: formatAmount(total, measure),
        ),
        _Stat(label: 'Days played', value: '$active of ${values.length}'),
        _Stat(
          label: time ? 'Average per day' : 'Views per day',
          value: formatAmount(average, measure),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: 20),
          ),
        ],
      ),
    ),
  );
}
