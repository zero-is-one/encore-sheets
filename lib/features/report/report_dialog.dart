import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/error_log.dart';
import '../../core/l10n/l10n.dart';
import '../../core/problem_report.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/widgets/reader_dialogs.dart';

/// Opens [ReportDialog] for [report] over whatever is on screen.
Future<void> showReportDialog(BuildContext context, ProblemReport report) =>
    showDialog<void>(
      context: context,
      // The card brings its own.
      barrierColor: Colors.transparent,
      builder: (context) => Material(
        type: MaterialType.transparency,
        child: ReportDialog(report),
      ),
    );

/// Report a problem: what the report says, then where to send it, as a
/// GitHub issue or an email. Either opens filled in, for the user to
/// finish and send; the app itself sends nothing.
class ReportDialog extends StatelessWidget {
  const ReportDialog(this.report, {this.open, super.key});

  final ProblemReport report;

  /// Opens an address outside the app (tests: records it).
  final Future<bool> Function(Uri address)? open;

  /// Opens [address]; if nothing can, copies the report to send by hand.
  Future<void> _send(BuildContext context, Uri address) async {
    final l10n = context.l10n;
    final overlay = Overlay.of(context, rootOverlay: true);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    var opened = false;
    try {
      opened =
          await (open ??
              (u) =>
                  launchUrl(u, mode: LaunchMode.externalApplication))(address);
    } on PlatformException catch (e) {
      debugPrint('Could not open the report: ${e.code}');
    }
    if (opened) {
      if (route?.isCurrent ?? false) navigator.pop();
      return;
    }
    await _copyAll();
    if (overlay.mounted) {
      showAppToastIn(
        overlay,
        l10n.reportNotOpened(ProblemReport.email),
        duration: const Duration(seconds: 7),
      );
    }
  }

  /// The whole report and the error log: too long to fill in by itself.
  Future<void> _copyAll() => Clipboard.setData(
    ClipboardData(text: '${report.details()}\n\n${ErrorLog.entries()}'),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final note = EncoreText.sans(
      size: TextSize.footnote,
      height: 1.4,
      color: EncoreColors.textTertiary,
    );
    return ReaderDialog(
      title: l10n.reportTitle,
      width: 460,
      onClose: () => Navigator.of(context).pop(),
      children: [
        const SizedBox(height: 14),
        Text(
          l10n.reportIntro,
          style: EncoreText.sans(
            size: TextSize.callout,
            height: 1.5,
            color: EncoreColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          constraints: const BoxConstraints(maxHeight: 150),
          decoration: BoxDecoration(
            color: EncoreColors.fillRaised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              report.details(),
              // English, whatever the app's language.
              textDirection: TextDirection.ltr,
              style: note,
            ),
          ),
        ),
        const SizedBox(height: 18),
        AmberButton(
          label: l10n.reportOnGitHub,
          icon: TablerIcons.brand_github,
          expand: true,
          onTap: () => unawaited(_send(context, report.issueUri)),
        ),
        const SizedBox(height: 6),
        Text(l10n.reportGitHubNote, textAlign: TextAlign.center, style: note),
        const SizedBox(height: 14),
        SoftButton(
          label: l10n.reportByEmail,
          icon: TablerIcons.mail,
          onTap: () => unawaited(
            _send(context, report.emailUri(l10n.supportFeedbackPrompt)),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.reportEmailNote(ProblemReport.email),
          textAlign: TextAlign.center,
          style: note,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () async {
            await _copyAll();
            if (context.mounted) showAppToast(context, l10n.reportCopied);
          },
          child: Text(
            l10n.reportCopyLog,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
