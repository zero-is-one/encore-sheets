import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../library/library.dart';
import '../models/score.dart';

/// Opens [score]'s PDF (its file in the library folder, or the bundled
/// test score) and builds with it; the document is null while loading.
class ScoreDocumentBuilder extends StatelessWidget {
  const ScoreDocumentBuilder({
    required this.score,
    required this.builder,
    super.key,
  });

  final Score score;
  final PdfDocumentViewBuilderFunction builder;

  @override
  Widget build(BuildContext context) {
    final path = Library.pathOf(score);
    // A new key per file (and per revision of it, after page edits) makes
    // the builder reopen the document.
    final key = ValueKey('${score.file}#${Library.revisionOf(score.id)}');
    return path == null
        ? PdfDocumentViewBuilder.asset(
            Library.assetOf(score),
            key: key,
            builder: builder,
          )
        : PdfDocumentViewBuilder.file(path, key: key, builder: builder);
  }
}

/// Opens [score]'s PDF for work outside a widget (export, search, page
/// edits). Dispose the document when done.
Future<PdfDocument> openScoreDocument(Score score) {
  final path = Library.pathOf(score);
  return path == null
      ? PdfDocument.openAsset(Library.assetOf(score))
      : PdfDocument.openFile(path);
}
