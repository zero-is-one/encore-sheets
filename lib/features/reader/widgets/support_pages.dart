import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/library/library.dart' show starterScoresCredit;
import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// Device and library details for support.
String deviceInformation(BuildContext context, String version) {
  final size = MediaQuery.sizeOf(context);
  final ratio = MediaQuery.devicePixelRatioOf(context);
  final lib = Library.shared;
  return [
    'Encore Sheets $version',
    'System: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    'Device: ${Platform.localHostname}',
    'Screen: ${size.width.round()} × ${size.height.round()} pt at ${ratio}x',
    'Locale: ${Platform.localeName}',
    'Library: ${lib.scores.length} scores, ${lib.setlists.length} setlists, '
        '${lib.trash.length} in Trash',
    'Storage: ${AppStorage.root?.path ?? 'in memory'}',
  ].join('\n');
}

const _help = '''
Turning pages: tap the right or left edge, swipe, or use a pedal or the arrow keys. Tap the middle to show the controls.

Marking up: hold the page (or touch it with a stylus), pick a tool, and tap Done. Layers keep teacher, fingering and performance markings apart.

Library: Scores lists everything; import PDFs, images or a scan from Import. Setlists play pieces in order, turning straight into the next one.

Practice: the piano button holds the metronome, tuner, recorder, keyboard and a linked recording with page cues.

Safety: Tools › Backup saves your library to a file; a snapshot is taken every day, and deleted scores wait 30 days in Trash.''';

const _privacy = '''
Your scores, markings, setlists, recordings and practice log stay on this device.

Nothing is sent anywhere unless you do it: sharing a file, syncing with a WebDAV folder you set up, or joining an ensemble session on your own network.

Encore Sheets has no account, no analytics and no advertising.''';

const _releaseNotes = '''
1.0.0
• Your library is saved: import PDFs and images, scan with the camera, or start from blank staff paper.
• Ink: pen, highlighter, eraser, shapes, stamps and text, with layers, undo and stylus pressure.
• Page editor, crop and straighten, reflow by systems, and search in the score's text.
• Setlists that save, play in order and share as a list, one PDF or a package.
• Metronome, tuner, recorder, keyboard and linked recordings with page cues.
• Logbook of your practice, with goals and PDF reports.
• Backup, snapshots, WebDAV sync and ensemble page turns.
• A new library starts with six short pieces and a setlist to try. $starterScoresCredit''';

/// Opens Support row [label].
Future<void> openSupportRow(
  BuildContext context,
  String label, {
  required String version,
  VoidCallback? onShowGuide,
}) async {
  switch (label) {
    case 'Quick start guide':
      onShowGuide?.call();
    case 'User guide' || 'Knowledge base':
      await _showText(context, label, _help);
    case 'Device information':
      final info = deviceInformation(context, version);
      await _showText(context, label, info, copy: info);
    case 'Feedback and support':
      final info = deviceInformation(context, version);
      await SharePlus.instance.share(
        ShareParams(
          subject: 'Encore Sheets feedback',
          text: 'What happened, and what you expected:\n\n\n---\n$info',
        ),
      );
    case 'Privacy policy':
      await _showText(context, label, _privacy);
    case 'Release notes' || 'Latest news':
      await _showText(context, label, _releaseNotes);
    case 'Website':
      await _showText(
        context,
        label,
        'Encore Sheets has no website yet. Use Feedback and support to get '
        'in touch.',
      );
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
          child: Text('Copy', style: EncoreText.sans(size: 14)),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          'Done',
          style: EncoreText.sans(size: 14, color: EncoreColors.amber),
        ),
      ),
    ],
  ),
);
