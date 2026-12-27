import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/csv_file.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_models.dart';
import '../logbook_share.dart';
import '../widgets/logbook_parts.dart';
import 'csv_preview.dart';
import 'practice_csv.dart';

/// Window width under which the export fills the screen.
const _fullScreenBelow = 600.0;

/// Asks what of [logs] (oldest first) to export as a CSV file, shows its
/// first rows, and shares it.
Future<void> showExportDialog(BuildContext context, List<DayLog> logs) =>
    showDialog<void>(
      context: context,
      barrierColor: EncoreColors.scrim,
      builder: (context) {
        final window = ExportDialog(logs: logs);
        if (MediaQuery.sizeOf(context).width < _fullScreenBelow) {
          return Dialog.fullscreen(
            backgroundColor: EncoreColors.ink,
            child: SafeArea(child: window),
          );
        }
        return Dialog(
          backgroundColor: EncoreColors.ink,
          clipBehavior: Clip.antiAlias,
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: EncoreColors.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: window,
          ),
        );
      },
    );

/// The Export practice log window: every entry or totals, the days, with or
/// without setlists, and the first rows of the file they make.
class ExportDialog extends StatefulWidget {
  const ExportDialog({required this.logs, super.key});

  final List<DayLog> logs;

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  late final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late final DateTime _first = firstPlayedDay(widget.logs) ?? _today;

  /// The quick choice of days in use; null for days picked on the calendar.
  CsvSpan? _span = CsvSpan.days90;
  late CsvChoice _choice = CsvChoice(
    from: csvSpanStart(CsvSpan.days90, _today, _first),
    to: _today,
  );
  CsvFile? _made;
  bool _busy = false;

  /// The file as chosen, made again only when that changes.
  CsvFile get _file =>
      _made ??= practiceCsv(context.l10n, _choice, widget.logs);

  void _choose(CsvChoice choice) => setState(() {
    _choice = choice;
    _made = null;
  });

  void _pickSpan(int i) {
    _span = CsvSpan.values[i];
    _choose(
      _choice.copyWith(from: csvSpanStart(_span!, _today, _first), to: _today),
    );
  }

  Future<void> _pickDay({required bool first}) async {
    final (from, to) = (_choice.from, _choice.to);
    final january = DateTime(_first.year);
    final day = await showDatePicker(
      context: context,
      initialDate: first ? from : to,
      firstDate: first ? (from.isBefore(january) ? from : january) : from,
      lastDate: first ? to : _today,
    );
    if (day == null || !mounted) return;
    _span = null;
    _choose(first ? _choice.copyWith(from: day) : _choice.copyWith(to: day));
  }

  Future<void> _export(BuildContext button) async {
    final l10n = context.l10n;
    final box = button.findRenderObject()! as RenderBox;
    setState(() => _busy = true);
    try {
      await sharePracticeCsv(
        _file,
        origin: box.localToGlobal(Offset.zero) & box.size,
      );
    } on Object {
      if (mounted) showAppToast(context, l10n.shareCouldNotShare);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => Column(
      // As high as what's in it; the whole window when it fills that.
      mainAxisSize: c.hasTightHeight ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        Flexible(
          fit: c.hasTightHeight ? FlexFit.tight : FlexFit.loose,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: _fields(narrow: c.maxWidth < 480),
          ),
        ),
        _footer(),
      ],
    ),
  );

  Widget _header() => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(24, 10, 10, 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            context.l10n.logbookExportTitle,
            style: EncoreText.serif(size: TextSize.headline),
          ),
        ),
        SizedBox.square(
          dimension: 44,
          child: Tap(
            onTap: () => Navigator.of(context).pop(),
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
        ),
      ],
    ),
  );

  Widget _fields({required bool narrow}) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          l10n.logbookExportRows,
          LogbookChoice(
            options: [l10n.logbookExportEveryEntry, l10n.logbookExportTotals],
            selected: _choice.totals ? 1 : 0,
            onSelect: (i) => _choose(_choice.copyWith(totals: i == 1)),
          ),
        ),
        if (_choice.totals)
          _field(
            l10n.logbookReportGroupBy,
            LogbookChoice(
              options: [for (final p in ReportPeriod.values) p.label(l10n)],
              selected: _choice.period.index,
              onSelect: (i) =>
                  _choose(_choice.copyWith(period: ReportPeriod.values[i])),
            ),
          ),
        _field(l10n.logbookExportDates, _dates(narrow), stacked: narrow),
        _setlists(),
        const SizedBox(height: 14),
        Text(
          l10n.logbookExportFirstRows.toUpperCase(),
          style: EncoreText.label(),
        ),
        const SizedBox(height: 8),
        CsvPreview(_file),
      ],
    );
  }

  Widget _dates(bool narrow) {
    final l10n = context.l10n;
    final format = DateFormat.yMMMd(l10n.localeName);
    Widget day(String label, {required bool first}) => SoftButton(
      label: label,
      icon: TablerIcons.calendar,
      height: 40,
      radius: 10,
      fontSize: 12.5,
      horizontal: 12,
      onTap: () => _pickDay(first: first),
    );
    return Column(
      crossAxisAlignment: narrow
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      spacing: 8,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: LogbookChoice(
            options: [
              l10n.logbookSpanDays(30),
              l10n.logbookSpanDays(90),
              l10n.logbookExportThisYear,
              l10n.logbookExportAll,
            ],
            selected: _span?.index ?? -1,
            onSelect: _pickSpan,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            day(
              l10n.logbookExportFrom(format.format(_choice.from)),
              first: true,
            ),
            day(l10n.logbookExportTo(format.format(_choice.to)), first: false),
          ],
        ),
      ],
    );
  }

  Widget _setlists() {
    final on = _choice.setlists;
    void toggle() => _choose(_choice.copyWith(setlists: !on));
    return _ruled(
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  context.l10n.logbookExportSetlists,
                  style: EncoreText.sans(),
                ),
                Text(
                  context.l10n.logbookExportSetlistsNote,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          EncoreSwitch(
            value: on,
            onTap: toggle,
            label: context.l10n.logbookExportSetlists,
          ),
        ],
      ),
    );
  }

  /// [label] and its [control], on one line or [stacked].
  Widget _field(String label, Widget control, {bool stacked = false}) {
    final name = Text(
      label,
      style: EncoreText.sans(
        size: TextSize.callout,
        color: EncoreColors.textTertiary,
      ),
    );
    return _ruled(
      stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [name, control],
            )
          : Row(
              children: [
                SizedBox(width: 96, child: name),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(fit: BoxFit.scaleDown, child: control),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _ruled(Widget child) => Container(
    constraints: const BoxConstraints(minHeight: 60),
    padding: const EdgeInsets.symmetric(vertical: 10),
    alignment: AlignmentDirectional.centerStart,
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: child,
  );

  Widget _footer() {
    final l10n = context.l10n;
    final file = _file;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: EncoreColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${file.name}.csv',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: TextSize.callout),
                ),
                Text(
                  l10n.logbookExportRowCount(file.rows.length),
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Builder(
            builder: (button) => AmberButton(
              label: l10n.logbookExportCsv,
              icon: TablerIcons.share,
              height: 40,
              radius: 10,
              fontSize: 12.5,
              horizontal: 14,
              onTap: _busy || file.rows.isEmpty
                  ? null
                  : () => unawaited(_export(button)),
            ),
          ),
        ],
      ),
    );
  }
}
