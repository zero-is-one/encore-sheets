import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';

/// What the Share card can send: three formats for a score, three for a
/// setlist.
enum ShareFormat {
  markedPdf(TablerIcons.file_type_pdf),
  cleanPdf(TablerIcons.file),
  editable(TablerIcons.file_pencil),
  textList(TablerIcons.list_numbers),
  combinedPdf(TablerIcons.files),
  package(TablerIcons.package);

  const ShareFormat(this.icon);

  final IconData icon;

  String title(AppLocalizations l10n) => switch (this) {
    markedPdf => l10n.shareFormatMarkedPdf,
    cleanPdf => l10n.shareFormatCleanPdf,
    editable => l10n.shareFormatEditable,
    textList => l10n.shareFormatTextList,
    combinedPdf => l10n.shareFormatCombinedPdf,
    package => l10n.shareFormatPackage,
  };

  String description(AppLocalizations l10n) => switch (this) {
    markedPdf => l10n.shareFormatMarkedPdfDescription,
    cleanPdf => l10n.shareFormatCleanPdfDescription,
    editable => l10n.shareFormatEditableDescription,
    textList => l10n.shareFormatTextListDescription,
    combinedPdf => l10n.shareFormatCombinedPdfDescription,
    package => l10n.shareFormatPackageDescription,
  };

  static const forScore = [markedPdf, cleanPdf, editable];
  static const forSetlist = [textList, combinedPdf, package];
}

/// How long an editable score's link stays open (by index, see
/// `expiryDays`).
List<String> shareExpiries(AppLocalizations l10n) => [
  l10n.shareExpiryNever,
  l10n.shareExpiryDays(1),
  l10n.shareExpiryDays(7),
  l10n.shareExpiryDays(30),
];

/// A setlist as numbered plain text, one score per line:
/// "1. Prelude in C Major — J. S. Bach (2 min)".
String setlistAsText(AppLocalizations l10n, Setlist setlist) => [
  for (final (i, s) in setlist.scores.indexed)
    l10n.shareTextListLine(i + 1, s.title, s.composer, s.minutes),
].join('\n');

/// The in-app link to a score or setlist.
/// Links by permanent uid, so they open on the user's other devices too.
String scoreLink(Score score) =>
    'encore://score/${score.uid.isEmpty ? score.id : score.uid}';
String setlistLink(Setlist setlist) =>
    'encore://setlist/${setlist.uid.isEmpty ? setlist.id : setlist.uid}';
