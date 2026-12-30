import 'dart:math';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import '../logbook_share.dart';
import '../widgets/logbook_page.dart';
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
    final l10n = context.l10n;
    final number = NumberFormat.decimalPattern(l10n.localeName);
    final rows = reportRows(l10n, report, logs);
    final minutes = reportMinutes(rows);
    final views = rows.fold(0, (s, r) => s + r.views);
    // The bars give way to the periods where there's little width.
    final barFlex = PhoneScreen.upright(context) ? 1 : 3;
    final top = rows.fold(0, (m, r) => max(m, r.minutes));
    return LogbookPage(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      children: [
        LogbookSubHeader(
          back: l10n.logbookTabReports,
          title: report.name,
          onBack: onBack,
          trailing: [
            SoftButton(
              icon: TablerIcons.pencil,
              tooltip: l10n.commonEdit,
              height: 36,
              radius: 10,
              horizontal: 12,
              onTap: onEdit,
            ),
            const SizedBox(width: 8),
            AmberButton(
              label: l10n.logbookSharePdf,
              icon: TablerIcons.share,
              height: 36,
              radius: 10,
              fontSize: 12.5,
              horizontal: 14,
              onTap: () => shareReport(l10n, report, logs),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          report.subtitle(l10n),
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
        const SizedBox(height: 16),
        LogbookTiles(
          tiles: [
            _total(l10n.logbookTimePlayed, formatMinutes(l10n, minutes)),
            _total(l10n.logbookViews, number.format(views)),
            _total(
              report.period.averageLabel(l10n),
              formatMinutes(
                l10n,
                rows.isEmpty ? 0 : (minutes / rows.length).round(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LogbookPanel(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              _row(
                l10n.logbookPeriod,
                l10n.logbookTime,
                l10n.logbookViews,
                barFlex: barFlex,
                header: true,
              ),
              for (final r in rows)
                _row(
                  r.label,
                  formatMinutes(l10n, r.minutes),
                  number.format(r.views),
                  barFlex: barFlex,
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
          Text(value, style: EncoreText.serif(size: TextSize.headline)),
        ],
      ),
    ),
  );

  Widget _row(
    String period,
    String time,
    String views, {
    required int barFlex,
    bool header = false,
    double fraction = 0,
  }) {
    final style = header
        ? EncoreText.label()
        : EncoreText.sans(size: TextSize.callout);
    return Container(
      height: header ? 32 : 44,
      decoration: BoxDecoration(
        border: header
            ? Border(bottom: BorderSide(color: EncoreColors.divider))
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(header ? period.toUpperCase() : period, style: style),
          ),
          Expanded(
            flex: barFlex,
            child: header
                ? const SizedBox()
                : Align(
                    alignment: AlignmentDirectional.centerStart,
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
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              header ? views.toUpperCase() : views,
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
