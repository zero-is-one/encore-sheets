import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../report/problem_messages.dart';
import '../job/import_report.dart';

/// A file that wasn't imported whole, and why: in plain words, with an
/// unexpected error's raw text under a collapsed "Technical details".
class ImportProblemRow extends StatefulWidget {
  const ImportProblemRow(this.outcome, {super.key});

  final ImportOutcome outcome;

  @override
  State<ImportProblemRow> createState() => _ImportProblemRowState();
}

class _ImportProblemRowState extends State<ImportProblemRow> {
  bool _details = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final outcome = widget.outcome;
    final problem = outcome.problem;
    final skipped = problem == ImportProblem.duplicate;
    final error = outcome.error;
    final reason = error != null
        ? friendlyError(l10n, error)
        : problem?.reason(l10n);
    final technical = [
      if (outcome.detail.isNotEmpty) outcome.detail,
      if (error != null) technicalError(error),
    ].join('\n');
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    );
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
              color: skipped ? EncoreColors.textTertiary : EncoreColors.rose,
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
                  style: EncoreText.sans(size: TextSize.callout),
                ),
                if (reason != null) Text(reason, style: muted),
                if (reason != null && outcome.scores.isNotEmpty)
                  Text(
                    l10n.browseScoresAdded(outcome.scores.length),
                    style: muted,
                  ),
                if (outcome.leftOut > 0)
                  Text(l10n.importTunesLeftOut(outcome.leftOut), style: muted),
                ReportLink('importing a file', error),
                if (technical.isNotEmpty) ...[
                  Tap(
                    radius: 6,
                    onTap: () => setState(() => _details = !_details),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          AppIcon(
                            _details
                                ? TablerIcons.chevron_down
                                : TablerIcons.chevron_right,
                            size: 12,
                            color: EncoreColors.textTertiary,
                            directional: !_details,
                          ),
                          Text(l10n.errorTechnicalDetails, style: muted),
                        ],
                      ),
                    ),
                  ),
                  if (_details)
                    SelectableText(
                      technical,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
