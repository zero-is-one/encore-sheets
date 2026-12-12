import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../../core/library/library_import.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/sample_data/sample_library.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/score_marks_json.dart';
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

/// A score's pages, ink and marks as they were before a page edit, to put
/// back with [restorePageEdits].
typedef PageEditsBefore = ({
  Uint8List pdf,
  Map<String, Object?> ink,
  ScoreMarks marks,
});

/// What [savePageEdits] is about to replace in [score], which has
/// [pageCount] pages in the editor.
Future<PageEditsBefore> pageEditsBefore(Score score, int pageCount) async {
  final marks = ScoreMarks.of(score.id);
  return (
    pdf: await assemblePdf(score, [
      for (var p = 1; p <= pageCount; p++)
        (source: 'self', page: p, quarterTurns: 0),
    ]),
    ink: ScoreInk.of(score.id).toJson(),
    marks: marksFromJson(score.id, marksToJson(marks)),
  );
}

/// Undoes a page edit: the score's PDF, ink and marks as [before] has them.
Future<void> restorePageEdits(Score score, PageEditsBefore before) async {
  final now = Library.shared.tryById(score.id);
  if (now == null) return;
  await Library.shared.replacePdf(now, before.pdf);
  ScoreInk.of(score.id).restore(before.ink);
  ScoreMarks.of(score.id)
    ..copyFrom(before.marks)
    ..changed();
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
    made.copyWith(composer: score.composer, era: score.era, tags: score.tags),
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
