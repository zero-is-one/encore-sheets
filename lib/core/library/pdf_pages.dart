import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

import '../models/score.dart';
import '../widgets/score_document.dart';
import 'library.dart';

/// One page of a PDF being put together: page [page] (1-based) of
/// [source] (`'self'`, `'score:<id>'` or a key into the extra files), turned
/// clockwise by [quarterTurns].
typedef PagePick = ({String source, int page, int quarterTurns});

/// Builds a PDF from [picks]: pages of [self], other library scores, or
/// [files] (PDF bytes by key).
Future<Uint8List> assemblePdf(
  Score self,
  List<PagePick> picks, {
  Map<String, Uint8List> files = const {},
}) async {
  final open = <String, PdfDocument>{};
  Future<PdfDocument> doc(String source) async {
    if (open[source] case final d?) return d;
    final PdfDocument d;
    if (source == 'self') {
      d = await openScoreDocument(self);
    } else if (source.startsWith('score:')) {
      final s = Library.shared.byId(int.parse(source.substring(6)));
      d = await openScoreDocument(s);
    } else {
      d = await PdfDocument.openData(files[source]!);
    }
    return open[source] = d;
  }

  final out = await PdfDocument.createNew(sourceName: 'assembled.pdf');
  try {
    final pages = <PdfPage>[];
    for (final p in picks) {
      final d = await doc(p.source);
      final page = d.pages[(p.page - 1).clamp(0, d.pages.length - 1)];
      pages.add(
        p.quarterTurns % 4 == 0
            ? page
            : page.rotatedBy(PdfPageRotation.values[p.quarterTurns % 4]),
      );
    }
    out.pages = pages;
    return await out.encodePdf();
  } finally {
    await out.dispose();
    for (final d in open.values) {
      await d.dispose();
    }
  }
}

/// Page count of a PDF in memory (1 if it can't be read).
Future<int> pdfPageCount(Uint8List bytes) async =>
    (await checkPdf(bytes)).pages ?? 1;

/// Opens a PDF in memory: its page count, or null when it can't be read
/// ([locked]: it asks for a password).
Future<({int? pages, bool locked})> checkPdf(Uint8List bytes) async {
  try {
    final d = await PdfDocument.openData(bytes);
    final n = d.pages.length;
    await d.dispose();
    return (pages: n == 0 ? null : n, locked: false);
  } on PdfPasswordException {
    return (pages: null, locked: true);
  } on Object {
    return (pages: null, locked: false);
  }
}
