import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/own_route.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/widgets/cloud_dialog.dart';
import '../job/import_job.dart';
import '../job/import_report.dart';
import 'import_problem_row.dart';

/// Runs [job] in a dialog that shows which file it's on and can cancel,
/// then what happened to each file, with a way to try the failed ones
/// again. Returns the report once the results are closed. An import where
/// every one of a single file's scores was added closes by itself.
///
/// A link may take the dialog away while [job] runs. It goes on, and this
/// returns only once it's done with its files: an empty report, as
/// [onUnseen] has said how it went.
Future<ImportReport> runImportDialog(
  BuildContext context,
  ImportJob job, {
  ValueChanged<ImportReport>? onUnseen,
}) async {
  Future<ImportReport>? running;
  final report = await showDialog<ImportReport>(
    context: context,
    barrierDismissible: false,
    barrierColor: EncoreColors.scrim,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 560),
        child: FrostedPanel(
          padding: const EdgeInsets.all(16),
          child: ImportRunView(job: job, onRunning: (run) => running = run),
        ),
      ),
    ),
  );
  if (report != null) return report;
  if (running case final run?) {
    final unseen = await run;
    onUnseen?.call(unseen);
  }
  return const ImportReport([]);
}

class ImportRunView extends StatefulWidget {
  const ImportRunView({required this.job, this.onRunning, super.key});

  final ImportJob job;

  /// Told of each run as it starts, and null once its results show.
  final ValueChanged<Future<ImportReport>?>? onRunning;

  @override
  State<ImportRunView> createState() => _ImportRunViewState();
}

class _ImportRunViewState extends State<ImportRunView> {
  ImportReport? _report;
  bool _stopping = false;
  late ImportJob _job = widget.job;

  /// What earlier runs did with the files not tried again.
  final _earlier = <ImportOutcome>[];

  /// What earlier runs did with the files being tried again.
  var _again = const <ImportOutcome>[];

  /// A run was cancelled: the files it left out aren't tried again.
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    _run(first: true);
  }

  void _run({bool first = false}) {
    final total = widget.job.units.length;
    final run = AppWork.during(_job.run).then((r) => _whole(r, total));
    widget.onRunning?.call(run);
    run.then((r) {
      if (!mounted) return;
      widget.onRunning?.call(null);
      final quiet = r.problems.isEmpty && !r.cancelled && r.total == 1;
      if (first && quiet) return closeOwnRoute(context, r);
      setState(() => _report = r);
    });
  }

  /// What all runs did, [r] being the last one's report.
  ImportReport _whole(ImportReport r, int total) {
    _cancelled |= r.cancelled;
    return ImportReport(
      [
        ..._earlier,
        // Books keep the tunes they had, also when stopped before them.
        for (final (i, o) in r.outcomes.indexed)
          i < _again.length ? o.after(_again[i].scores) : o,
        for (final o in _again.skip(r.outcomes.length))
          if (o.scores.isNotEmpty) o,
      ],
      total: total,
      cancelled: _cancelled,
    );
  }

  /// Imports the files that failed again, keeping what the rest did.
  void _retry(ImportReport r) {
    final again = r.retryable;
    setState(() {
      _earlier
        ..clear()
        ..addAll(r.outcomes.where((o) => !again.contains(o)));
      _again = again;
      _job = _job.retry([for (final o in again) o.unit!]);
      _stopping = false;
      _report = null;
    });
    _run();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: _report == null ? _progress(context) : _results(context, _report!),
  );

  Widget _progress(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: _job.progress,
      builder: (context, p, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          CloudDialogTitle(l10n.importProgressTitle(p.index + 1, p.total)),
          Text(
            _stopping ? l10n.importProgressStopping : p.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textSecondary,
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: p.total == 0 ? null : (p.index + 0.5) / p.total,
              minHeight: 6,
              color: EncoreColors.amber,
              backgroundColor: EncoreColors.fillActive,
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: SoftButton(
              label: l10n.commonCancel,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: _stopping
                  ? null
                  : () {
                      _job.cancel();
                      setState(() => _stopping = true);
                    },
            ),
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context, ImportReport r) {
    final l10n = context.l10n;
    final problems = r.problems;
    final note = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        CloudDialogTitle(l10n.importResultsTitle(r.succeeded, r.total)),
        if (r.cancelled) Text(l10n.importResultsCancelled, style: note),
        if (problems.isEmpty && !r.cancelled)
          Text(l10n.importResultsAllAdded, style: note),
        if (problems.isNotEmpty)
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [for (final o in problems) ImportProblemRow(o)],
            ),
          ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (r.retryable.isNotEmpty)
              SoftButton(
                label: l10n.importResultsRetry,
                height: 38,
                radius: 10,
                fontSize: 13,
                horizontal: 14,
                onTap: () => _retry(r),
              ),
            AmberButton(
              label: l10n.commonDone,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 18,
              onTap: () => Navigator.of(context).pop(r),
            ),
          ],
        ),
      ],
    );
  }
}
