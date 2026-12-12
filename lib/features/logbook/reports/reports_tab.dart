import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_models.dart';
import '../practice_log.dart';
import 'report_editor.dart';
import 'report_view.dart';

/// Report templates to share as a PDF with a teacher or colleague. Tap a
/// report to see its results; its circled arrow edits it.
class ReportsTab extends StatefulWidget {
  const ReportsTab({required this.logs, super.key});

  final List<DayLog> logs;

  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  final _reports = PracticeLog.shared.reports;

  /// Every change to the reports is saved.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    PracticeLog.shared.changed();
  }

  /// The report open, and whether it's open for editing.
  ({int index, bool editing})? _open;

  @override
  Widget build(BuildContext context) {
    if (_open case (:final index, :final editing)) {
      void back() => setState(() => _open = null);
      return editing
          ? ReportEditor(
              report: _reports[index],
              onChanged: (r) => setState(() => _reports[index] = r),
              onDelete: () {
                final reports = _reports;
                final report = reports[index];
                setState(() {
                  reports.removeAt(index);
                  _open = null;
                });
                showUndoToast(context, context.l10n.logbookReportDeleted, () {
                  if (reports.contains(report)) return;
                  reports.insert(index.clamp(0, reports.length), report);
                  PracticeLog.shared.changed();
                  if (mounted) super.setState(() {});
                });
              },
              onBack: back,
            )
          : ReportView(
              report: _reports[index],
              logs: widget.logs,
              onEdit: () =>
                  setState(() => _open = (index: index, editing: true)),
              onBack: back,
            );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: [
        Text(
          context.l10n.logbookReportsIntro,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textMuted,
          ),
        ),
        const SizedBox(height: 16),
        for (final (i, r) in _reports.indexed) ...[
          _ReportTile(
            report: r,
            onOpen: () => setState(() => _open = (index: i, editing: false)),
            onEdit: () => setState(() => _open = (index: i, editing: true)),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SoftButton(
            label: context.l10n.logbookNewReport,
            icon: TablerIcons.plus,
            height: 44,
            radius: 12,
            onTap: () => setState(() {
              _reports.add(
                const ReportTemplate(
                  name: 'New report',
                  period: ReportPeriod.week,
                  span: 4,
                ),
              );
              _open = (index: _reports.length - 1, editing: true);
            }),
          ),
        ),
      ],
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({
    required this.report,
    required this.onOpen,
    required this.onEdit,
  });

  final ReportTemplate report;
  final VoidCallback onOpen;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onOpen,
    radius: 14,
    color: EncoreColors.ink,
    border: Border.all(color: EncoreColors.divider),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 48,
            decoration: BoxDecoration(
              color: EncoreColors.paperWhite,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Center(
              child: AppIcon(
                TablerIcons.file_analytics,
                size: 18,
                color: EncoreColors.stage,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    weight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  report.subtitle(context.l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          SizedBox.square(
            dimension: 44,
            child: Tap(
              onTap: onEdit,
              tooltip: context.l10n.commonEdit,
              radius: 22,
              child: const Center(
                child: AppIcon(
                  TablerIcons.circle_arrow_right,
                  directional: true,
                  size: 20,
                  color: EncoreColors.amber,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
