import 'dart:io';

import 'package:intl/intl.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/library.dart';
import '../../../../core/library/pdf_sources.dart';
import '../../../../core/models/score.dart';
import '../../../../core/widgets/score_document.dart';
import '../../../import/cloud/cloud_service.dart';
import '../../../import/other_apps/other_app.dart';

/// The name of the service or app [s] came from ('' if it's neither).
String sourcePlace(AppLocalizations l10n, PdfSource s) =>
    CloudService.values.asNameMap()[s.from]?.label(l10n) ??
    OtherApp.values.asNameMap()[s.from]?.label(l10n) ??
    '';

/// "From Google Drive › Lessons", for the File tab.
String sourceText(AppLocalizations l10n, PdfSource? s) {
  if (s == null) return l10n.fileFromUnknown;
  final place = sourcePlace(l10n, s);
  return switch (s.origin) {
    PdfOrigin.scan => l10n.fileFromScan,
    PdfOrigin.paper => l10n.fileFromPaper,
    PdfOrigin.syncFolder => l10n.fileFromSync,
    PdfOrigin.cloud || PdfOrigin.otherApp when place.isNotEmpty =>
      l10n.fileFrom([place, if (s.folder.isNotEmpty) s.folder].join(' › ')),
    _ when s.name.isNotEmpty => l10n.fileFrom(s.name),
    _ => l10n.fileFromUnknown,
  };
}

/// "December 12", with the year when it isn't this one.
String fileDate(AppLocalizations l10n, DateTime d) {
  final day = d.toLocal();
  return (day.year == DateTime.now().year
          ? DateFormat.MMMMd(l10n.localeName)
          : DateFormat.yMMMMd(l10n.localeName))
      .format(day);
}

/// What the File tab says of a PDF once it has looked into it.
typedef PdfFacts = ({int? bytes, bool? searchable});

/// The most pages looked through for words: a scan has none on any page,
/// and a book with words has them early.
const _pagesRead = 20;

/// [score]'s PDF: its size on disk, and whether it has words to search.
/// Null for what can't be read.
Future<PdfFacts> readPdfFacts(Score score) async {
  int? bytes;
  bool? searchable;
  try {
    if (Library.pathOf(score) case final path?) {
      bytes = await File(path).length();
    }
  } on Object {
    bytes = null;
  }
  try {
    final doc = await openScoreDocument(score);
    try {
      searchable = false;
      for (final page in doc.pages.take(_pagesRead)) {
        final text = await page.loadText();
        if (text != null && text.fullText.trim().isNotEmpty) {
          searchable = true;
          break;
        }
      }
    } finally {
      await doc.dispose();
    }
  } on Object {
    searchable = null;
  }
  return (bytes: bytes, searchable: searchable);
}
