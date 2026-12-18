import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/build_info.dart';
import '../../../core/device_name.dart';
import '../../../core/error_log.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/problem_report.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/website.dart';
import '../../report/report_dialog.dart';

/// The app's name, never translated.
const _appName = 'Encore Sheets';

/// Device and library details for support. Kept in English on purpose:
/// it is diagnostic text copied or sent to the developers.
String deviceInformation(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final ratio = MediaQuery.devicePixelRatioOf(context);
  final lib = Library.shared;
  return [
    '$_appName ${BuildInfo.full}',
    'System: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    'Device: ${DeviceName.current}',
    'Screen: ${size.width.round()} × ${size.height.round()} pt at ${ratio}x',
    'Locale: ${Platform.localeName}',
    'Library: ${lib.scores.length} scores, ${lib.setlists.length} setlists, '
        '${lib.trash.length} in Trash',
    'Storage: ${AppStorage.root?.path ?? 'in memory'}',
  ].join('\n');
}

/// The rows of the Support popup.
enum SupportRow {
  userGuide,
  touchGestures,
  knowledgeBase,
  deviceInfo,
  reportProblem,
  shareDiagnostics,
  feedback,
  website,
  privacy,
  latestNews,
  releaseNotes;

  /// The row's label, also the title of the page it opens.
  String label(AppLocalizations l10n) => switch (this) {
    userGuide => l10n.supportUserGuide,
    touchGestures => l10n.supportTouchGestures,
    knowledgeBase => l10n.supportKnowledgeBase,
    deviceInfo => l10n.supportDeviceInfo,
    reportProblem => l10n.reportOpen,
    shareDiagnostics => l10n.supportShareDiagnostics,
    feedback => l10n.supportFeedback,
    website => l10n.supportWebsite,
    privacy => l10n.supportPrivacy,
    latestNews => l10n.supportLatestNews,
    releaseNotes => l10n.supportReleaseNotes,
  };

  /// The page of the website the row opens, or null for rows that stay in
  /// the app.
  Uri? get page => switch (this) {
    userGuide => Website.guide,
    knowledgeBase => Website.help,
    website => Website.home,
    privacy => Website.privacy,
    latestNews => Website.news,
    touchGestures ||
    deviceInfo ||
    reportProblem ||
    shareDiagnostics ||
    feedback ||
    releaseNotes => null,
  };
}

/// The user guide, one paragraph per topic: shown when the online guide
/// can't open.
String _help(AppLocalizations l10n) => [
  l10n.helpReading,
  l10n.helpMarkup,
  l10n.helpImporting,
  l10n.helpOrganizing,
  l10n.helpPracticeTools,
  l10n.helpKeepSafe(Library.keepDays),
].join('\n\n');

/// The privacy policy in short: shown when the online policy can't open.
String _privacy(AppLocalizations l10n) => [
  l10n.privacyLocal(_appName),
  l10n.privacyChosen,
  l10n.privacyAssistants,
  l10n.privacyCamera,
].join('\n\n');

/// Release notes: the version, then a bulleted list.
String _releaseNotes(AppLocalizations l10n) => [
  '1.0.0',
  for (final item in [
    l10n.releaseNotesImporting,
    l10n.releaseNotesOtherApps,
    l10n.releaseNotesReading,
    l10n.releaseNotesMarkup,
    l10n.releaseNotesOrganizing,
    l10n.releaseNotesSetlistPlay,
    l10n.releaseNotesPracticeLog,
    l10n.releaseNotesPerformSync,
    l10n.releaseNotesAssistants,
  ])
    '• $item',
].join('\n');

/// Opens Support [row]: its page of the website in the browser, or a page
/// in the app. When the website can't open (offline, no browser), the
/// guide, privacy policy and news fall back to their text in the app.
Future<void> openSupportRow(BuildContext context, SupportRow row) async {
  final l10n = context.l10n;
  final title = row.label(l10n);
  final page = row.page;
  if (page != null && await _launch(page)) return;
  if (!context.mounted) return;
  switch (row) {
    case SupportRow.userGuide:
      await _showText(context, title, _help(l10n));
    case SupportRow.website || SupportRow.knowledgeBase:
      await _showText(context, title, l10n.supportLinkFailed('$page'));
    case SupportRow.deviceInfo:
      final info = deviceInformation(context);
      await _showText(context, title, info, copy: info);
    case SupportRow.reportProblem:
      await showReportDialog(context, ProblemReport.noticed());
    case SupportRow.shareDiagnostics:
      await SharePlus.instance.share(
        ShareParams(
          subject: l10n.supportDiagnosticsSubject,
          text: '${deviceInformation(context)}\n\n${ErrorLog.entries()}',
        ),
      );
    case SupportRow.feedback:
      final info = deviceInformation(context);
      await SharePlus.instance.share(
        ShareParams(
          subject: l10n.supportFeedbackSubject(_appName),
          text: '${l10n.supportFeedbackPrompt}\n\n\n---\n$info',
        ),
      );
    case SupportRow.privacy:
      await _showText(context, title, _privacy(l10n));
    case SupportRow.releaseNotes || SupportRow.latestNews:
      await _showText(context, title, _releaseNotes(l10n));
    // Settings › Support shows the gesture guide itself (`SupportPage`).
    case SupportRow.touchGestures:
      break;
  }
}

/// Opens [page] in the browser; false when it couldn't.
Future<bool> _launch(Uri page) async {
  try {
    return await launchUrl(page, mode: LaunchMode.externalApplication);
  } on PlatformException {
    return false;
  }
}

Future<void> _showText(
  BuildContext context,
  String title,
  String body, {
  String? copy,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    backgroundColor: EncoreColors.ink,
    title: Text(title, style: EncoreText.serif(size: TextSize.headline)),
    content: SingleChildScrollView(
      child: SelectableText(
        body,
        style: EncoreText.sans(
          size: TextSize.callout,
          height: 1.5,
          color: EncoreColors.textPrimary,
        ),
      ),
    ),
    actions: [
      if (copy != null)
        TextButton(
          onPressed: () => Clipboard.setData(ClipboardData(text: copy)),
          child: Text(
            context.l10n.commonCopy,
            style: EncoreText.sans(size: TextSize.body),
          ),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          context.l10n.commonDone,
          style: EncoreText.sans(
            size: TextSize.body,
            color: EncoreColors.amber,
          ),
        ),
      ),
    ],
  ),
);
