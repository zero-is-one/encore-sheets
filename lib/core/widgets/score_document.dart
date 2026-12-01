import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../library/library.dart';
import '../models/score.dart';

/// Opens [score]'s PDF and builds with it. The document is null while it
/// loads, which it doesn't when something already holds it open (as the
/// reader does for a setlist's other pieces).
class ScoreDocumentBuilder extends StatelessWidget {
  const ScoreDocumentBuilder({
    required this.score,
    required this.builder,
    super.key,
  });

  final Score score;
  final PdfDocumentViewBuilderFunction builder;

  @override
  Widget build(BuildContext context) => PdfDocumentViewBuilder(
    documentRef: scoreDocumentRef(score),
    builder: builder,
  );
}

/// The shared reference to [score]'s PDF (its file in the library folder,
/// or the bundled test score). pdfrx keeps one open document per key, and
/// everything listening to it shares that document. The key includes the
/// revision, so after a page edit the new file is opened.
PdfDocumentRef scoreDocumentRef(Score score) {
  final path = Library.pathOf(score);
  final revision = [Library.revisionOf(score.id)];
  if (path != null) {
    return PdfDocumentRefFile(path, key: PdfDocumentRefKey(path, revision));
  }
  final asset = Library.assetOf(score);
  return PdfDocumentRefAsset(asset, key: PdfDocumentRefKey(asset, revision));
}

/// Opens [score]'s PDF for work outside a widget (export, search, page
/// edits). Dispose the document when done.
Future<PdfDocument> openScoreDocument(Score score) {
  final path = Library.pathOf(score);
  return path == null
      ? PdfDocument.openAsset(Library.assetOf(score))
      : PdfDocument.openFile(path);
}
