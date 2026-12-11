import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/page_shape.dart';
import '../annotation/ink/ink_model.dart';

/// Waits for pdfrx to measure every page of [document], then hands [ink]
/// the pages' shapes ([ScoreInk.aspectOf]).
Future<void> givePageShapes(PdfDocument document, ScoreInk ink) async {
  if (!pagesMeasured(document)) await measurePages(document);
  final aspects = [
    for (var i = 0; i < document.pages.length; i++) pageAspect(document, i),
  ];
  ink.aspectOf = (page) =>
      page >= 0 && page < aspects.length ? aspects[page] : letterAspect;
}
