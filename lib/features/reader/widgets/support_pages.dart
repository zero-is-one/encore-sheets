import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/build_info/build_info.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart' show starterScoresCredit;
import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// The app's name, never translated.
const _appName = 'Encore Sheets';

/// Device and library details for support. Kept in English on purpose:
/// it is diagnostic text copied or sent to the developers.
String deviceInformation(BuildContext context, String version) {
  final size = MediaQuery.sizeOf(context);
  final ratio = MediaQuery.devicePixelRatioOf(context);
  final lib = Library.shared;
  return [
    '$_appName $version',
    'System: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    'Device: ${Platform.localHostname}',
    'Screen: ${size.width.round()} × ${size.height.round()} pt at ${ratio}x',
    'Locale: ${Platform.localeName}',
    'Library: ${lib.scores.length} scores, ${lib.setlists.length} setlists, '
        '${lib.trash.length} in Trash',
    'Storage: ${AppStorage.root?.path ?? 'in memory'}',
    if (buildInfo.value.known) buildInfo.value.describe(),
  ].join('\n');
}

/// The rows of the Support popup.
enum SupportRow {
  quickStart,
  userGuide,
  knowledgeBase,
  deviceInfo,
  feedback,
  website,
  privacy,
  latestNews,
  releaseNotes;

  /// The row's label, also the title of the page it opens.
  String label(AppLocalizations l10n) => switch (this) {
    quickStart => l10n.supportQuickStart,
    userGuide => l10n.supportUserGuide,
    knowledgeBase => l10n.supportKnowledgeBase,
    deviceInfo => l10n.supportDeviceInfo,
    feedback => l10n.supportFeedback,
    website => l10n.supportWebsite,
    privacy => l10n.supportPrivacy,
    latestNews => l10n.supportLatestNews,
    releaseNotes => l10n.supportReleaseNotes,
  };
}

/// The user guide, one paragraph per topic.
String _help(AppLocalizations l10n) => [
  l10n.helpTurningPages,
  l10n.helpMarkingUp,
  l10n.helpLibrary,
  l10n.helpPractice,
  l10n.helpSafety,
].join('\n\n');

String _privacy(AppLocalizations l10n) => [
  l10n.privacyOnDevice,
  l10n.privacyNothingSent,
  l10n.privacyNoAccount(_appName),
].join('\n\n');

/// Release notes: the version, then a bulleted list.
String _releaseNotes(AppLocalizations l10n) => [
  '1.0.0',
  for (final item in [
    l10n.releaseNotesLibrary,
    l10n.releaseNotesInk,
    l10n.releaseNotesPageEditor,
    l10n.releaseNotesSetlists,
    l10n.releaseNotesPractice,
    l10n.releaseNotesLogbook,
    l10n.releaseNotesBackup,
    l10n.releaseNotesStarter(starterScoresCredit),
  ])
    '• $item',
].join('\n');

/// Opens Support [row].
Future<void> openSupportRow(
  BuildContext context,
  SupportRow row, {
  required String version,
  VoidCallback? onShowGuide,
}) async {
  final l10n = context.l10n;
  final title = row.label(l10n);
  switch (row) {
    case SupportRow.quickStart:
      onShowGuide?.call();
    case SupportRow.userGuide || SupportRow.knowledgeBase:
      await _showText(context, title, _help(l10n));
    case SupportRow.deviceInfo:
      final info = deviceInformation(context, version);
      await _showText(context, title, info, copy: info);
    case SupportRow.feedback:
      final info = deviceInformation(context, version);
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
    case SupportRow.website:
      await _showText(context, title, l10n.supportNoWebsite(_appName));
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
    title: Text(title, style: EncoreText.serif(size: 22)),
    content: SingleChildScrollView(
      child: SelectableText(
        body,
        style: EncoreText.sans(
          size: 13.5,
          height: 1.5,
          color: EncoreColors.white(0.8),
        ),
      ),
    ),
    actions: [
      if (copy != null)
        TextButton(
          onPressed: () => Clipboard.setData(ClipboardData(text: copy)),
          child: Text(
            context.l10n.commonCopy,
            style: EncoreText.sans(size: 14),
          ),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          context.l10n.commonDone,
          style: EncoreText.sans(size: 14, color: EncoreColors.amber),
        ),
      ),
    ],
  ),
);
