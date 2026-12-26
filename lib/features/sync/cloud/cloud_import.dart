import 'dart:io';

import 'package:file_selector/file_selector.dart';

import '../../../core/library/library.dart';
import '../../../core/library/library_import.dart';
import '../../../core/library/pdf_sources.dart';
import '../../import/job/import_readers.dart';
import '../../import/job/import_units.dart';

/// Kinds of file "Search for new files" makes scores from.
const folderImportKinds = {
  ImportKind.pdf,
  ImportKind.image,
  ImportKind.text,
  ImportKind.chordPro,
  ImportKind.word,
};

/// Whether a file found in the sync folder could become a score.
bool importableInFolder(String name) =>
    folderImportKinds.contains(ImportKind.of(name));

/// Imports [file] (found in the sync folder as [name]) into [library] as a
/// new score, with the normal import rules. Returns the score's uid, or null when the
/// file can't make one. Throws [LibraryGone] when a restore puts another
/// library in place meanwhile.
Future<String?> importFolderFile(
  Library library,
  File file,
  String name,
) async {
  try {
    final unit = ImportUnit(ImportKind.of(name), [
      XFile(file.path, name: name),
    ]);
    final read = (await readUnits(unit, pdfTitles: true)).single;
    final s = await library.importPdf(
      read.pdf,
      fileName: name,
      title: read.title.isEmpty ? null : read.title,
      composer: read.composer.isEmpty ? null : read.composer,
      source: PdfSource(origin: PdfOrigin.syncFolder, name: name),
    );
    return s.uid;
  } on LibraryGone {
    rethrow;
  } on Object {
    return null;
  }
}
