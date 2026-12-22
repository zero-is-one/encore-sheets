import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';

/// What the Share card can send: three formats for a score, three for a
/// setlist.
enum ShareFormat {
  markedPdf(TablerIcons.file_type_pdf),
  cleanPdf(TablerIcons.file),
  encoreFile(TablerIcons.file_pencil),
  textList(TablerIcons.list_numbers),
  combinedPdf(TablerIcons.files),
  package(TablerIcons.package);

  const ShareFormat(this.icon);

  final IconData icon;

  String title(AppLocalizations l10n) => switch (this) {
    markedPdf => l10n.shareFormatMarkedPdf,
    cleanPdf => l10n.shareFormatCleanPdf,
    encoreFile => l10n.shareFormatEncoreFile,
    textList => l10n.shareFormatTextList,
    combinedPdf => l10n.shareFormatCombinedPdf,
    package => l10n.shareFormatPackage,
  };

  String description(AppLocalizations l10n) => switch (this) {
    markedPdf => l10n.shareFormatMarkedPdfDescription,
    cleanPdf => l10n.shareFormatCleanPdfDescription,
    encoreFile => l10n.shareFormatEncoreFileDescription,
    textList => l10n.shareFormatTextListDescription,
    combinedPdf => l10n.shareFormatCombinedPdfDescription,
    package => l10n.shareFormatPackageDescription,
  };

  /// Can hold some of a score's pages. An Encore file is the whole score:
  /// its bookmarks, links and crops point at pages by number.
  bool get takesPages => this == markedPdf || this == cleanPdf;

  static const forScore = [markedPdf, cleanPdf, encoreFile];
  static const forSetlist = [textList, combinedPdf, package];
}

/// A setlist as numbered plain text, one score per line:
/// "1. Prelude in C Major — J. S. Bach".
String setlistAsText(AppLocalizations l10n, Setlist setlist) => [
  for (final (i, s) in setlist.scores.indexed)
    s.composer.trim().isEmpty
        ? l10n.shareTextLineTitle(i + 1, s.title)
        : l10n.shareTextLine(i + 1, s.title, s.composer),
].join('\n');

/// The in-app link to a score or setlist.
/// Links by permanent uid, so they open on the user's other devices too.
String scoreLink(Score score) =>
    'encore://score/${score.uid.isEmpty ? score.id : score.uid}';
String setlistLink(Setlist setlist) =>
    'encore://setlist/${setlist.uid.isEmpty ? setlist.id : setlist.uid}';
