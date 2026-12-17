import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/error_log.dart';
import '../../core/l10n/friendly_error.dart';
import '../../core/l10n/l10n.dart';
import '../../core/problem_report.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/unseen_problem.dart';
import '../../core/widgets/app_toast.dart';
import 'report_dialog.dart';

/// The app's overlay, for [showProblemToast]: take it before waiting on
/// anything, as the widget may be gone by the time something fails.
OverlayState? appOverlay(BuildContext context) =>
    Overlay.maybeOf(context, rootOverlay: true);

/// Says that something failed: [message] gets [error] in plain words. An
/// unexpected error ([isUnexpected]) is logged too, and the toast has a
/// Report button. [where] says what the app was doing, in English.
void showProblemToast(
  OverlayState? overlay,
  String where,
  Object error,
  StackTrace stack,
  String Function(String reason) message,
) {
  if (overlay == null || !overlay.mounted) return;
  final l10n = overlay.context.l10n;
  final text = message(friendlyError(l10n, error));
  if (!isUnexpected(error)) return showAppToastIn(overlay, text);
  ErrorLog.record(where, error, stack);
  _offer(overlay, text, ProblemReport.of(where, error, stack));
}

/// Offers to report the error that disturbed the last session, if there was
/// one.
void offerUnseenProblem(OverlayState? overlay) {
  if (overlay == null || !overlay.mounted) return;
  final report = UnseenProblem.take();
  if (report == null) return;
  _offer(overlay, overlay.context.l10n.reportLastTime, report);
}

void _offer(OverlayState overlay, String text, ProblemReport report) =>
    showActionToastIn(
      overlay,
      text,
      action: overlay.context.l10n.reportAction,
      onAction: () => unawaited(showReportDialog(overlay.context, report)),
    );

/// Under an error message that stays on screen: opens a report of [error].
/// Nothing at all for an error that isn't a bug ([isUnexpected]).
class ReportLink extends StatelessWidget {
  const ReportLink(this.where, this.error, {super.key});

  /// What the app was doing, in English.
  final String where;
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final e = error;
    if (e == null || !isUnexpected(e)) return const SizedBox.shrink();
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: TextButton(
        onPressed: () =>
            unawaited(showReportDialog(context, ProblemReport.of(where, e))),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          foregroundColor: EncoreColors.amber,
        ),
        child: Text(
          context.l10n.reportLink,
          style: EncoreText.sans(
            size: TextSize.footnote,
            weight: FontWeight.w600,
            color: EncoreColors.amber,
          ),
        ),
      ),
    );
  }
}
