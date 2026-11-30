import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../../core/library/library_import.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/sample_data/sample_library.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/marks/score_marks.dart';
import 'page_editor_model.dart';

/// PDF files picked with Insert › From a file, by source key.
typedef PickedPdfs = Map<String, Uint8List>;

/// Rewrites [score]'s PDF as the editor has it, and moves its ink and
/// marks to follow their pages. Returns the updated score.
Future<Score> savePageEdits(
  Score score,
  PageEditorModel model,
  PickedPdfs files,
) async {
  final bytes = await assemblePdf(score, model.picks, files: files);
  final updated = await Library.shared.replacePdf(score, bytes);
  final order = model.order;
  ScoreInk.of(score.id).remapPages(order);
  ScoreMarks.of(score.id).remapPages(order);
  return updated;
}

/// Makes a new score of the selected pages, named [model.extractName].
Future<Score> extractPages(
  Score score,
  PageEditorModel model,
  PickedPdfs files,
) async {
  final bytes = await assemblePdf(score, model.selectedPicks, files: files);
  final title = model.extractName;
  final made = await Library.shared.importPdf(
    bytes,
    fileName: '$title.pdf',
    title: title,
  );
  Library.shared.update(
    made.copyWith(
      composer: score.composer,
      era: score.era,
      tags: score.tags,
      cover: score.cover,
    ),
  );
  return made;
}

/// Asks for a PDF to insert pages from; null when cancelled.
Future<({String key, String name, int pages, Uint8List bytes})?>
pickPdfToInsert() async {
  final f = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'PDF',
        extensions: ['pdf'],
        mimeTypes: ['application/pdf'],
        uniformTypeIdentifiers: ['com.adobe.pdf'],
      ),
    ],
  );
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  return (
    key: 'file:${DateTime.now().microsecondsSinceEpoch}',
    name: f.name,
    pages: await pdfPageCount(bytes),
    bytes: bytes,
  );
}
