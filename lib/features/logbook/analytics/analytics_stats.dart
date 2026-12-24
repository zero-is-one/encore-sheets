import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../logbook_models.dart';

/// Three figures over the charted days: the total, how many days had any
/// playing, and the average on those days. Time in [values] is in seconds,
/// rounded only to be shown, so short sessions count too.
class AnalyticsStats extends StatelessWidget {
  const AnalyticsStats({
    required this.values,
    required this.measure,
    super.key,
  });

  final List<int> values;
  final LogbookMeasure measure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = values.fold(0, (a, b) => a + b);
    final active = values.where((v) => v > 0).length;
    final average = active == 0 ? 0 : (total / active).round();
    final time = measure == LogbookMeasure.time;
    String amount(int v) =>
        formatAmount(l10n, time ? toMinutes(v) : v, measure);
    return Row(
      spacing: 12,
      children: [
        _Stat(
          label: time ? l10n.logbookTotalTime : l10n.logbookTotalViews,
          value: amount(total),
        ),
        _Stat(
          label: l10n.logbookDaysPlayed,
          value: l10n.logbookDaysPlayedValue(active, values.length),
        ),
        _Stat(
          label: time ? l10n.logbookAveragePerDay : l10n.logbookViewsPerDay,
          value: amount(average),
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
        color: EncoreColors.fillFaint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.headline),
          ),
        ],
      ),
    ),
  );
}
