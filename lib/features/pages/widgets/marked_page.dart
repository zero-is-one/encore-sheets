import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/models/score.dart';
import '../../reader/marks/page_markings.dart';

/// Page [pageNumber] (1-based) of the score's PDF with its markings.
class MarkedPage extends StatelessWidget {
  const MarkedPage({
    required this.score,
    required this.document,
    required this.pageNumber,
    super.key,
  });

  final Score score;
  final PdfDocument document;
  final int pageNumber;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      PdfPageView(
        document: document,
        pageNumber: pageNumber,
        decoration: const BoxDecoration(color: Colors.white),
      ),
      PageMarkings(scoreId: score.id, document: document, page: pageNumber - 1),
    ],
  );
}
