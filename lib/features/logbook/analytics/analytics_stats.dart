import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import '../widgets/logbook_page.dart';

/// Three figures over the charted days: the total, how many days had any
/// playing, and the average on those days. Time in [values] is in seconds,
/// rounded only to be shown, so short sessions count too. With a [streak], a
/// fourth: the days practiced in a row. Four that don't fit side by side
/// make two rows; an upright phone lays them out as [LogbookTiles].
class AnalyticsStats extends StatelessWidget {
  const AnalyticsStats({
    required this.values,
    required this.measure,
    this.streak,
    super.key,
  });

  final List<int> values;
  final LogbookMeasure measure;
  final PracticeStreak? streak;

  /// Width from which four figures fit in one row.
  static const _fourWide = 520.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = values.fold(0, (a, b) => a + b);
    final active = values.where((v) => v > 0).length;
    final average = active == 0 ? 0 : (total / active).round();
    final time = measure == LogbookMeasure.time;
    String amount(int v) =>
        formatAmount(l10n, time ? toMinutes(v) : v, measure);
    final stats = [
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
      if (streak case final s?)
        _Stat(
          label: l10n.logbookStreak,
          value: l10n.logbookSpanDays(s.days),
          note: s.days > 0 && !s.today ? l10n.logbookStreakSoFar : null,
        ),
    ];
    if (PhoneScreen.upright(context)) return LogbookTiles(tiles: stats);
    Widget row(List<Widget> children) => Row(spacing: 12, children: children);
    return LayoutBuilder(
      builder: (context, c) => stats.length < 4 || c.maxWidth >= _fourWide
          ? row(stats)
          : Column(
              spacing: 12,
              children: [row(stats.sublist(0, 2)), row(stats.sublist(2))],
            ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.note});

  final String label;
  final String value;

  /// A few small words after the value.
  final String? note;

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
          if (note case final note?)
            // Shrinks rather than losing the note, which says the streak
            // goes on.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 5,
                children: [
                  _value,
                  Text(
                    note,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      weight: FontWeight.w500,
                      color: EncoreColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else if (PhoneScreen.either(context))
            // Whole, if smaller, rather than cut.
            FittedBox(fit: BoxFit.scaleDown, child: _value)
          else
            _value,
        ],
      ),
    ),
  );

  Widget get _value => Text(
    value,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.serif(size: TextSize.headline),
  );
}
