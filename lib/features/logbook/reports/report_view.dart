import 'dart:math';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import '../logbook_share.dart';
import '../widgets/logbook_parts.dart';

/// A report's results: totals, then a row per period with its time and
/// views. Share PDF (top right) sends it as a PDF.
class ReportView extends StatelessWidget {
  const ReportView({
    required this.report,
    required this.logs,
    required this.onEdit,
    required this.onBack,
    super.key,
  });

  final ReportTemplate report;
  final List<DayLog> logs;
  final VoidCallback onEdit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final rows = reportRows(report, logs);
    final minutes = rows.fold(0, (s, r) => s + r.minutes);
    final views = rows.fold(0, (s, r) => s + r.views);
    final top = rows.fold(0, (m, r) => max(m, r.minutes));
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      children: [
        LogbookSubHeader(
          back: 'Reports',
          title: report.name,
          onBack: onBack,
          trailing: [
            SoftButton(
              icon: TablerIcons.pencil,
              height: 36,
              radius: 10,
              horizontal: 12,
              onTap: onEdit,
            ),
            const SizedBox(width: 8),
            AmberButton(
              label: 'Share PDF',
              icon: TablerIcons.share,
              height: 36,
              radius: 10,
              fontSize: 12.5,
              horizontal: 14,
              onTap: () => shareReport(report, logs),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${report.scope} · ${report.summary}',
          style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.5)),
        ),
        const SizedBox(height: 16),
        Row(
          spacing: 12,
          children: [
            _total('Time played', formatMinutes(minutes)),
            _total('Views', '$views'),
            _total(
              'Average per ${report.period.unit}',
              formatMinutes(rows.isEmpty ? 0 : (minutes / rows.length).round()),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LogbookPanel(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              _row('Period', 'Time', 'Views', header: true),
              for (final r in rows)
                _row(
                  r.label,
                  formatMinutes(r.minutes),
                  '${r.views}',
                  fraction: top == 0 ? 0 : r.minutes / top,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _total(String label, String value) => Expanded(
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
          Text(value, style: EncoreText.serif(size: 20)),
        ],
      ),
    ),
  );

  Widget _row(
    String period,
    String time,
    String views, {
    bool header = false,
    double fraction = 0,
  }) {
    final style = header
        ? EncoreText.label(size: 11)
        : EncoreText.sans(size: 13.5);
    return Container(
      height: header ? 32 : 44,
      decoration: BoxDecoration(
        border: header
            ? Border(bottom: BorderSide(color: EncoreColors.white(0.08)))
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(header ? period.toUpperCase() : period, style: style),
          ),
          Expanded(
            flex: 3,
            child: header
                ? const SizedBox()
                : Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: max(fraction, 0.02),
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: EncoreColors.amber.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
          ),
          SizedBox(
            width: 80,
            child: Text(
              header ? time.toUpperCase() : time,
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              header ? views.toUpperCase() : views,
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
