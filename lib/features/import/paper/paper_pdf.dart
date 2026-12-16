import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

import '../templates.dart';
import 'own_papers.dart';
import 'paper.dart';

/// [pages] blank pages of [paper] as a PDF. An own paper with several
/// pages repeats them in order: 6 pages of a 2-page sheet are three sets.
Future<Uint8List> paperPdf(Paper paper, int pages) async {
  switch (paper) {
    case BuiltInPaper(:final template):
      return templatePdf(template, pages: pages);
    case final OwnPaper p:
      final bytes = await OwnPapers.shared.read(p);
      final from = await PdfDocument.openData(bytes);
      try {
        final out = await PdfDocument.createNew(sourceName: 'paper.pdf');
        try {
          out.pages = [
            for (final i in repeatedPages(from.pages.length, pages))
              from.pages[i],
          ];
          return await out.encodePdf();
        } finally {
          await out.dispose();
        }
      } finally {
        await from.dispose();
      }
  }
}

/// Which page (from 0) of a paper of [count] pages each of [pages] blank
/// pages is.
List<int> repeatedPages(int count, int pages) => [
  for (var i = 0; i < pages; i++) i % count,
];
