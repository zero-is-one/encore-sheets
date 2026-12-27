import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../reader/score_details/details_properties.dart' show formatLength;

/// What the Share card can make.
enum ShareFormat {
  pdf(TablerIcons.file_type_pdf),
  encoreFile(TablerIcons.package),
  textList(TablerIcons.list_numbers),
  spreadsheet(TablerIcons.file_spreadsheet);

  const ShareFormat(this.icon);

  final IconData icon;

  String title(AppLocalizations l10n) => switch (this) {
    pdf => l10n.shareFormatPdf,
    encoreFile => l10n.shareFormatEncoreFile,
    textList => l10n.shareFormatTextList,
    spreadsheet => l10n.shareFormatSpreadsheet,
  };

  String description(AppLocalizations l10n) => switch (this) {
    pdf => l10n.shareFormatPdfDescription,
    encoreFile => l10n.shareFormatEncoreFileDescription,
    textList => l10n.shareFormatTextListDescription,
    spreadsheet => l10n.shareFormatSpreadsheetDescription,
  };

  /// For a score on its own. A list of one score says nothing.
  static const forScore = [pdf, encoreFile];
}

/// [scores] as numbered plain text, one per line, with how long each takes
/// when that's known: "1. Prelude in C Major — J. S. Bach (2:50)".
String scoresAsText(AppLocalizations l10n, List<Score> scores) =>
    [for (final (i, s) in scores.indexed) _textLine(l10n, i + 1, s)].join('\n');

String _textLine(AppLocalizations l10n, int number, Score s) {
  final line = s.composer.trim().isEmpty
      ? l10n.shareTextLineTitle(number, s.title)
      : l10n.shareTextLine(number, s.title, s.composer);
  return switch (s.seconds) {
    final seconds? => l10n.shareTextTimed(line, formatLength(seconds)),
    null => line,
  };
}

/// The in-app link to a score or setlist.
/// Links by permanent uid, so they open on the user's other devices too.
String scoreLink(Score score) =>
    'encore://score/${score.uid.isEmpty ? score.id : score.uid}';
String setlistLink(Setlist setlist) =>
    'encore://setlist/${setlist.uid.isEmpty ? setlist.id : setlist.uid}';
