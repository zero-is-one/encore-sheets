import 'dart:typed_data';

import '../../core/library/earlier_versions.dart';
import '../../core/library/library_import.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/library/pick_pdf.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/marks/score_marks.dart';
import '../trash/earlier_version_actions.dart';
import 'page_editor_model.dart';
import 'turn_marks.dart';

/// PDF files picked with Insert › From a file, by source key.
typedef PickedPdfs = Map<String, Uint8List>;

/// Rewrites [score]'s PDF as the editor has it, and moves its ink and
/// marks to follow their pages. The score as it was goes to the Trash:
/// returns that version, for Undo ([undoToEarlierVersion]).
Future<EarlierVersion> savePageEdits(
  Score score,
  PageEditorModel model,
  PickedPdfs files,
) async {
  final now = Library.shared.liveScore(score.id) ?? score;
  final turns = [for (final p in model.picks) p.quarterTurns % 4];
  final turned = turns.any((t) => t != 0);
  final aspects = turned ? await pageAspects(now) : const <double>[];
  final bytes = await assemblePdf(now, model.picks, files: files);
  final before = await keepEarlierVersion(
    now,
    // Until Undo is gone.
    settle: undoToastDuration + const Duration(seconds: 1),
  );
  await Library.shared.replacePdf(now, bytes);
  final order = model.order;
  ScoreInk.of(score.id).remapPages(order);
  ScoreMarks.of(score.id).remapPages(order);
  if (turned) {
    turnScoreInk(ScoreInk.of(score.id), order, turns, aspects);
    turnScoreMarks(ScoreMarks.of(score.id), turns);
  }
  return before;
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
  final f = await pickPdf();
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  return (
    key: 'file:${DateTime.now().microsecondsSinceEpoch}',
    name: f.name,
    pages: await pdfPageCount(bytes),
    bytes: bytes,
  );
}
