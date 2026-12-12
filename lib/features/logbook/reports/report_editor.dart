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

/// Edits a report template: its name, what it covers, how its rows are
/// grouped and how far back it goes.
class ReportEditor extends StatefulWidget {
  const ReportEditor({
    required this.report,
    required this.onChanged,
    required this.onDelete,
    required this.onBack,
    super.key,
  });

  final ReportTemplate report;
  final ValueChanged<ReportTemplate> onChanged;
  final VoidCallback onDelete;
  final VoidCallback onBack;

  @override
  State<ReportEditor> createState() => _ReportEditorState();
}

class _ReportEditorState extends State<ReportEditor> {
  late final _name = TextEditingController(text: widget.report.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = widget.report;
    final include = r.items && r.setlists ? 2 : (r.setlists ? 1 : 0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      children: [
        LogbookSubHeader(
          back: l10n.logbookTabReports,
          title: l10n.logbookEditReport,
          onBack: widget.onBack,
          trailing: [
            SoftButton(
              icon: TablerIcons.trash,
              height: 36,
              radius: 10,
              horizontal: 12,
              onTap: widget.onDelete,
            ),
          ],
        ),
        const SizedBox(height: 16),
        LogbookPanel(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              _field(
                l10n.logbookReportName,
                TextField(
                  controller: _name,
                  textAlign: TextAlign.end,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    weight: FontWeight.w500,
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: l10n.logbookReportNameHint,
                  ),
                  onChanged: (v) => widget.onChanged(r.copyWith(name: v)),
                ),
                fill: true,
              ),
              _field(
                l10n.logbookReportInclude,
                LogbookChoice(
                  options: [
                    l10n.logbookItems,
                    l10n.logbookSetlists,
                    l10n.logbookBoth,
                  ],
                  selected: include,
                  onSelect: (i) => widget.onChanged(
                    r.copyWith(
                      items: i != 1,
                      setlists: i != 0,
                      target: (id: null, title: null),
                    ),
                  ),
                ),
              ),
              _field(
                l10n.logbookGoalAbout,
                TargetPicker(
                  label: r.targetTitle ?? l10n.logbookEverythingIncluded,
                  allLabel: l10n.logbookEverythingIncluded,
                  targets: [
                    for (final t in logbookTargets())
                      if (t.subject == LogbookSubject.items
                          ? r.items
                          : r.setlists)
                        t,
                  ],
                  onPicked: (t) => widget.onChanged(
                    r.copyWith(target: (id: t?.id, title: t?.title)),
                  ),
                ),
              ),
              _field(
                l10n.logbookReportGroupBy,
                LogbookChoice(
                  options: [
                    l10n.logbookDay,
                    l10n.logbookWeek,
                    l10n.logbookMonth,
                  ],
                  selected: r.period.index,
                  onSelect: (i) => widget.onChanged(
                    r.copyWith(period: ReportPeriod.values[i]),
                  ),
                ),
              ),
              _field(l10n.logbookReportGoBack, _span(l10n, r), last: true),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            l10n.logbookReportEditorFooter,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    Widget control, {
    bool last = false,
    bool fill = false,
  }) => Container(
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
        if (fill)
          Expanded(child: control)
        else
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(fit: BoxFit.scaleDown, child: control),
            ),
          ),
      ],
    ),
  );

  Widget _span(AppLocalizations l10n, ReportTemplate r) {
    final max = switch (r.period) {
      ReportPeriod.day => 90,
      ReportPeriod.week => 52,
      ReportPeriod.month => 24,
    };
    final span = r.span.clamp(1, max);
    Widget button(IconData icon, int delta) => SoftButton(
      icon: icon,
      height: 36,
      radius: 10,
      horizontal: 12,
      onTap: () =>
          widget.onChanged(r.copyWith(span: (span + delta).clamp(1, max))),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(TablerIcons.minus, -1),
        SizedBox(
          width: 110,
          child: Text(
            r.period.span(l10n, span),
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w500,
            ),
          ),
        ),
        button(TablerIcons.plus, 1),
      ],
    );
  }
}
