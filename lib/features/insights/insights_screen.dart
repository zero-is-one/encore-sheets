import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/settings_split_view.dart';
import 'analytics/analytics_tab.dart';
import 'goals/goals_tab.dart';
import 'insights_models.dart';
import 'insights_sample_data.dart';
import 'reports/reports_tab.dart';
import 'widgets/insights_parts.dart';

/// Insights (Tools menu): what you've played and for how long. Analytics,
/// Goals and Reports sit in a sidebar when the window is wide enough, and
/// as tabs along the top otherwise. Prototype on sample data: nothing is
/// tracked or saved yet.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({this.logs, super.key});

  /// Days to show; the sample logs when null.
  final List<DayLog>? logs;

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const InsightsScreen()));

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

/// Window width from which the tabs move into a sidebar.
const _sidebarWidth = 720.0;

const _tabs = [
  (TablerIcons.chart_bar, 'Analytics'),
  (TablerIcons.target_arrow, 'Goals'),
  (TablerIcons.file_analytics, 'Reports'),
];

class _InsightsScreenState extends State<InsightsScreen> {
  var _tab = 0;
  late final _logs = widget.logs ?? sampleDayLogs;

  @override
  Widget build(BuildContext context) {
    // Kept alive, so an open goal or report survives switching tabs.
    final content = IndexedStack(
      index: _tab,
      children: [
        AnalyticsTab(logs: _logs),
        GoalsTab(logs: _logs),
        ReportsTab(logs: _logs),
      ],
    );
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= _sidebarWidth;
            return Column(
              children: [
                _header(),
                Expanded(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _sidebar(),
                            Expanded(child: content),
                          ],
                        )
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                              child: SizedBox(
                                width: double.infinity,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: InsightsChoice(
                                    options: [for (final t in _tabs) t.$2],
                                    selected: _tab,
                                    onSelect: (i) => setState(() => _tab = i),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(child: content),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// "Insights" title and close button, 72 high like the Tools menu's.
  Widget _header() => Container(
    height: 72,
    padding: const EdgeInsets.only(left: 24, right: 12),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
    ),
    child: Row(
      children: [
        const AppIcon(
          TablerIcons.chart_dots,
          size: 18,
          color: EncoreColors.amber,
        ),
        const SizedBox(width: 12),
        Expanded(child: Text('Insights', style: EncoreText.serif(size: 22))),
        Text(
          'Last ${_logs.length} days',
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.4)),
        ),
        const SizedBox(width: 12),
        SizedBox.square(
          dimension: 44,
          child: Tap(
            onTap: () => Navigator.of(context).maybePop(),
            radius: 8,
            child: Center(
              child: AppIcon(
                TablerIcons.x,
                size: 16,
                color: EncoreColors.white(0.7),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _sidebar() => Container(
    width: 200,
    padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      border: Border(right: BorderSide(color: EncoreColors.white(0.06))),
    ),
    child: Column(
      spacing: 2,
      children: [
        for (final (i, (icon, label)) in _tabs.indexed)
          SettingsNavItem(
            icon: icon,
            label: label,
            selected: i == _tab,
            onTap: () => setState(() => _tab = i),
          ),
      ],
    ),
  );
}
