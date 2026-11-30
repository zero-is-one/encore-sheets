import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';

/// What the Share card can send: three formats for a score, three for a
/// setlist.
enum ShareFormat {
  markedPdf(
    TablerIcons.file_type_pdf,
    'PDF with markings',
    'Pages as you see them, with your markings',
  ),
  cleanPdf(
    TablerIcons.file,
    'Clean PDF',
    'The original pages, without your markings',
  ),
  editable(
    TablerIcons.file_pencil,
    'Editable score',
    'A copy others can open and mark up in Encore',
  ),
  textList(
    TablerIcons.list_numbers,
    'Text list',
    'Titles, composers and timings as plain text',
  ),
  combinedPdf(
    TablerIcons.files,
    'Combined PDF',
    'Every score in setlist order, in one file',
  ),
  package(
    TablerIcons.package,
    'Package',
    'Scores, order and markings in one Encore file',
  );

  const ShareFormat(this.icon, this.title, this.description);

  final IconData icon;
  final String title;
  final String description;

  static const forScore = [markedPdf, cleanPdf, editable];
  static const forSetlist = [textList, combinedPdf, package];
}

/// How long an editable score's link stays open.
const shareExpiries = ['Never', '1 day', '7 days', '30 days'];

/// A setlist as numbered plain text, one score per line:
/// "1. Prelude in C Major — J. S. Bach (2 min)".
String setlistAsText(Setlist setlist) => [
  for (final (i, s) in setlist.scores.indexed)
    '${i + 1}. ${s.title} — ${s.composer} (${s.minutes} min)',
].join('\n');

/// The in-app link to a score or setlist.
/// Links by permanent uid, so they open on the user's other devices too.
String scoreLink(Score score) =>
    'encore://score/${score.uid.isEmpty ? score.id : score.uid}';
String setlistLink(Setlist setlist) =>
    'encore://setlist/${setlist.uid.isEmpty ? setlist.id : setlist.uid}';
