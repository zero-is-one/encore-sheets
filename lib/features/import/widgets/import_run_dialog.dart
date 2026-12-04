import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/widgets/cloud_dialog.dart';
import '../job/import_job.dart';
import '../job/import_report.dart';

/// Runs [job] in a dialog that shows which file it's on and can cancel,
/// then what happened to each file. Returns the report once the results
/// are closed. An import where every one of a single file's scores was
/// added closes by itself.
Future<ImportReport> runImportDialog(
  BuildContext context,
  ImportJob job,
) async {
  final report = await showDialog<ImportReport>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x99000000),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 560),
        child: FrostedPanel(
          padding: const EdgeInsets.all(16),
          child: ImportRunView(job: job),
        ),
      ),
    ),
  );
  return report ?? const ImportReport([]);
}

class ImportRunView extends StatefulWidget {
  const ImportRunView({required this.job, super.key});

  final ImportJob job;

  @override
  State<ImportRunView> createState() => _ImportRunViewState();
}

class _ImportRunViewState extends State<ImportRunView> {
  ImportReport? _report;
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    widget.job.run().then((r) {
      if (!mounted) return;
      final quiet = r.problems.isEmpty && !r.cancelled && r.total == 1;
      if (quiet) return Navigator.of(context).pop(r);
      setState(() => _report = r);
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: _report == null ? _progress(context) : _results(context, _report!),
  );

  Widget _progress(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: widget.job.progress,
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
            style: EncoreText.sans(size: 13, color: EncoreColors.white(0.7)),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: p.total == 0 ? null : (p.index + 0.5) / p.total,
              minHeight: 6,
              color: EncoreColors.amber,
              backgroundColor: EncoreColors.white(0.1),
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
                      widget.job.cancel();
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
    final note = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.6));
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
              children: [for (final o in problems) _ProblemRow(o)],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AmberButton(
            label: l10n.commonDone,
            height: 38,
            radius: 10,
            fontSize: 13,
            horizontal: 18,
            onTap: () => Navigator.of(context).pop(r),
          ),
        ),
      ],
    );
  }
}

/// A file that wasn't imported, and why.
class _ProblemRow extends StatelessWidget {
  const _ProblemRow(this.outcome);

  final ImportOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final problem = outcome.problem!;
    final skipped = problem == ImportProblem.duplicate;
    final reason = [
      problem.reason(l10n),
      if (outcome.detail.isNotEmpty) outcome.detail,
    ].join(': ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AppIcon(
              skipped ? TablerIcons.copy : TablerIcons.alert_triangle,
              size: 14,
              color: skipped ? EncoreColors.white(0.55) : EncoreColors.rose,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  outcome.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13.5),
                ),
                Text(
                  reason,
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
