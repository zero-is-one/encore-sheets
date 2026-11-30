import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import '../widgets/logbook_parts.dart';
import 'analytics_stats.dart';
import 'day_bars.dart';

/// The past ninety days as a bar per day, for items or setlists, by time
/// or views. Tapping a day lists what was played that day, most first;
/// tapping one of those charts just that item or setlist.
class AnalyticsTab extends StatefulWidget {
  const AnalyticsTab({required this.logs, super.key});

  final List<DayLog> logs;

  @override
  State<AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<AnalyticsTab> {
  var _subject = LogbookSubject.items;
  var _measure = LogbookMeasure.time;
  late int _day = widget.logs.length - 1;

  /// The item or setlist being charted on its own, if any.
  PlayEntry? _focus;

  @override
  Widget build(BuildContext context) {
    final logs = widget.logs;
    final values = [
      for (final l in logs) l.total(_subject, _measure, id: _focus?.id),
    ];
    final day = logs[_day];
    final ranked = day.ranked(_subject, _measure);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          children: [
            LogbookChoice(
              options: const ['Items', 'Setlists'],
              selected: _subject.index,
              onSelect: (i) => setState(() {
                _subject = LogbookSubject.values[i];
                _focus = null;
              }),
            ),
            LogbookChoice(
              options: const ['Time', 'Views'],
              selected: _measure.index,
              onSelect: (i) =>
                  setState(() => _measure = LogbookMeasure.values[i]),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AnalyticsStats(values: values, measure: _measure),
        const SizedBox(height: 16),
        LogbookPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _chartTitle(),
              const SizedBox(height: 12),
              DayBars(
                days: [for (final l in logs) l.date],
                values: values,
                selected: _day,
                onSelect: (i) => setState(() => _day = i),
                maxLabel: (m) =>
                    formatAmount(m, _measure) +
                    (_measure == LogbookMeasure.views ? ' views' : ''),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LogbookPanel(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LogbookCaption(
                '${formatDay(day.date)} · '
                '${_amountLabel(day.total(_subject, _measure))}',
              ),
              if (ranked.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                  child: Text(
                    _subject == LogbookSubject.items
                        ? 'No scores played on this day.'
                        : 'No setlists played on this day.',
                    style: EncoreText.sans(
                      size: 13,
                      color: EncoreColors.white(0.45),
                    ),
                  ),
                ),
              for (final e in ranked)
                LogbookRow(
                  title: e.title,
                  value: _amountLabel(e.amount(_measure)),
                  selected: e.id == _focus?.id,
                  onTap: () =>
                      setState(() => _focus = e.id == _focus?.id ? null : e),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _amountLabel(int v) => _measure == LogbookMeasure.time
      ? formatMinutes(v)
      : '$v view${v == 1 ? '' : 's'}';

  /// "Last 90 days", or the charted item with a button to go back to all.
  Widget _chartTitle() {
    final focus = _focus;
    final all = _subject == LogbookSubject.items
        ? 'All scores and bookmarks'
        : 'All setlists';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                focus?.title ?? all,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: 15, weight: FontWeight.w500),
              ),
              Text(
                'Last ${widget.logs.length} days · tap a day for details',
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ],
          ),
        ),
        if (focus != null)
          SoftButton(
            label: 'Show all',
            icon: TablerIcons.x,
            height: 34,
            radius: 10,
            fontSize: 12.5,
            horizontal: 12,
            onTap: () => setState(() => _focus = null),
          ),
      ],
    );
  }
}
