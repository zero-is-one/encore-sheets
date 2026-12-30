import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/phone.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/settings_split_view.dart';
import 'analytics/analytics_tab.dart';
import 'export/export_dialog.dart';
import 'goals/goals_tab.dart';
import 'logbook_math.dart';
import 'logbook_models.dart';
import 'practice_log.dart';
import 'reports/reports_tab.dart';
import 'widgets/logbook_page.dart';
import 'widgets/logbook_parts.dart';
import 'widgets/logging_toggle.dart';

/// Logbook (Tools menu): what you've played and for how long. Analytics,
/// Goals and Reports sit in a sidebar when the window is wide enough, and
/// as tabs along the top otherwise. On a phone everything scrolls together
/// and only the tabs stay, with Close beside them. Export in the header
/// saves the log as a spreadsheet. Once the switch at the top is on, the
/// reader records every visit ([PracticeLog]).
class LogbookScreen extends StatefulWidget {
  const LogbookScreen({this.logs, super.key});

  /// Days to show; the sample logs when null.
  final List<DayLog>? logs;

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const LogbookScreen()));

  @override
  State<LogbookScreen> createState() => _LogbookScreenState();
}

/// Window width from which the tabs move into a sidebar.
const _sidebarWidth = 720.0;

/// The tabs' icons and labels.
List<(IconData, String)> _tabs(AppLocalizations l10n) => [
  (TablerIcons.chart_bar, l10n.logbookTabAnalytics),
  (TablerIcons.target_arrow, l10n.logbookTabGoals),
  (TablerIcons.file_analytics, l10n.logbookTabReports),
];

class _LogbookScreenState extends State<LogbookScreen> {
  var _tab = 0;

  /// A phone's one scroll, and how far it goes until the tabs stick.
  final _scroll = ScrollController();
  double _untilTabs = 0;

  /// Every day logged, for goals and reports.
  late List<DayLog> _logs = _read();

  List<DayLog> _read() => widget.logs ?? PracticeLog.shared.days();

  /// The days the Analytics tab charts.
  List<DayLog> get _recent => _logs.length > logbookChartDays
      ? _logs.sublist(_logs.length - logbookChartDays)
      : _logs;

  @override
  void initState() {
    super.initState();
    PracticeLog.shared.addListener(_logChanged);
  }

  @override
  void dispose() {
    PracticeLog.shared.removeListener(_logChanged);
    _scroll.dispose();
    super.dispose();
  }

  /// An entry was corrected: the charts, goals and reports follow.
  void _logChanged() => setState(() => _logs = _read());

  @override
  Widget build(BuildContext context) {
    final pages = [
      AnalyticsTab(
        logs: _recent,
        // From every day logged: it can be longer than the chart. While
        // the log is off, days go by unrecorded.
        streak: widget.logs != null || PracticeLog.shared.enabled
            ? practiceStreak(_logs)
            : null,
        editable: widget.logs == null && !PracticeLog.shared.isSample,
      ),
      GoalsTab(logs: _logs),
      ReportsTab(logs: _logs),
    ];
    if (PhoneScreen.either(context)) return _phone(pages);
    // Kept alive, so an open goal or report survives switching tabs.
    final content = IndexedStack(index: _tab, children: pages);
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= _sidebarWidth;
            return Column(
              children: [
                _header(c.maxWidth),
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: LoggingToggle(),
                ),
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
                                  child: _choice(),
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

  Widget _choice() => LogbookChoice(
    options: [for (final t in _tabs(context.l10n)) t.$2],
    selected: _tab,
    onSelect: (i) {
      setState(() => _tab = i);
      _toTop();
    },
  );

  /// Another tab or page opened further down starts where the tabs stick.
  void _toTop() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients && _scroll.offset > _untilTabs) {
      _scroll.jumpTo(_untilTabs);
    }
  });

  Widget _phone(List<Widget> pages) => Scaffold(
    backgroundColor: EncoreColors.night,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, c) => CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(child: _header(c.maxWidth)),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: LoggingToggle(),
              ),
            ),
            SliverLayoutBuilder(
              builder: (context, s) {
                _untilTabs = s.precedingScrollExtent;
                final above = s.viewportMainAxisExtent - s.remainingPaintExtent;
                // The header's own Close is going, or gone.
                final close = _untilTabs - above > _headerHeight / 2;
                return PinnedHeaderSliver(child: _phoneTabs(close: close));
              },
            ),
            SliverToBoxAdapter(
              child: LogbookScroll(
                toTop: _toTop,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Kept alive, as in the stack.
                    for (final (i, page) in pages.indexed)
                      Visibility(
                        visible: i == _tab,
                        maintainState: true,
                        child: page,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _phoneTabs({required bool close}) => ColoredBox(
    color: EncoreColors.night,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 12, 4),
      child: SizedBox(
        height: 44,
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: _choice(),
              ),
            ),
            if (close) _close(),
          ],
        ),
      ),
    ),
  );

  static const _headerHeight = 72.0;

  Widget _close() => SizedBox.square(
    dimension: 44,
    child: Tap(
      onTap: () => Navigator.of(context).maybePop(),
      tooltip: context.l10n.commonClose,
      radius: 8,
      child: Center(
        child: AppIcon(
          TablerIcons.x,
          size: 16,
          color: EncoreColors.textSecondary,
        ),
      ),
    ),
  );

  /// "Logbook" title, Export and close button, 72 high like the Tools
  /// menu's. Export is just its icon in a [width] with no sidebar.
  Widget _header(double width) => Container(
    height: _headerHeight,
    padding: const EdgeInsetsDirectional.only(start: 24, end: 12),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: Row(
      children: [
        AppIcon(
          TablerIcons.notebook,
          size: 18,
          color: EncoreColors.textSecondary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            context.l10n.logbookTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.headline),
          ),
        ),
        if (width >= 360) ...[
          Text(
            context.l10n.logbookLastDays(_recent.length),
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
          const SizedBox(width: 12),
        ],
        SoftButton(
          label: width >= _sidebarWidth ? context.l10n.logbookExport : null,
          tooltip: context.l10n.logbookExport,
          icon: TablerIcons.share,
          height: 40,
          radius: 10,
          fontSize: 12.5,
          horizontal: 14,
          onTap: () => showExportDialog(context, _logs),
        ),
        const SizedBox(width: 4),
        _close(),
      ],
    ),
  );

  Widget _sidebar() => Container(
    width: 200,
    padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      border: BorderDirectional(end: BorderSide(color: EncoreColors.divider)),
    ),
    child: Column(
      spacing: 2,
      children: [
        for (final (i, (icon, label)) in _tabs(context.l10n).indexed)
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
