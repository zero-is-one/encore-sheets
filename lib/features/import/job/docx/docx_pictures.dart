import 'dart:math' as math;

import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';

import '../../../../core/pdf/pdf_text.dart';
import '../song_sheet_rows.dart';
import 'docx_model.dart';
import 'docx_pdf.dart';

/// [doc] with the paragraphs the bundled fonts can't print (Chinese,
/// Hebrew and the like) drawn as pictures, each in the look of its first
/// words. Drawn here, on the main isolate; the printing can then run in
/// the background.
Future<DocxDocument> withDrawnText(DocxDocument doc) async {
  final text = await PdfText.load();
  if (!_anyBlock(doc.blocks, text)) return doc;
  final drawer = _Drawer(
    text,
    pageHeight: doc.pageHeight - doc.margins.top - doc.margins.bottom,
    // A very long text drawn whole takes a lot of memory.
    sharpness: doc.blocks.length > 300 ? 2 : 3,
  );
  return DocxDocument(
    title: doc.title,
    pageWidth: doc.pageWidth,
    pageHeight: doc.pageHeight,
    margins: doc.margins,
    blocks: await drawer.blocks(
      doc.blocks,
      doc.pageWidth - doc.margins.left - doc.margins.right,
    ),
  );
}

bool _anyBlock(List<DocBlock> blocks, PdfText text) => blocks.any(
  (b) => switch (b) {
    DocParagraph() => _uncovered(b, text),
    DocTable(:final rows) => rows.any(
      (r) => r.any((c) => _anyBlock(c.blocks, text)),
    ),
    DocPageBreak() => false,
  },
);

bool _uncovered(DocParagraph p, PdfText text) =>
    !text.covers(printableText(p.label)) ||
    p.inlines.any(
      (i) =>
          i is DocText &&
          !text.covers(
            printableText(i.style.caps ? i.text.toUpperCase() : i.text),
          ),
    );

class _Drawer {
  _Drawer(this.text, {required this.pageHeight, required this.sharpness});

  final PdfText text;
  final double pageHeight;
  final double sharpness;

  Future<List<DocBlock>> blocks(List<DocBlock> blocks, double width) async => [
    for (final b in blocks)
      switch (b) {
        DocParagraph() => _uncovered(b, text) ? await _paragraph(b, width) : b,
        DocTable() => await _table(b, width),
        DocPageBreak() => b,
      },
  ];

  Future<DocTable> _table(DocTable t, double width) async {
    final rows = <List<DocCell>>[];
    for (final row in t.rows) {
      final widths = cellWidths(t, row, width);
      rows.add([
        for (final (i, cell) in row.indexed)
          DocCell(await blocks(cell.blocks, widths[i]), span: cell.span),
      ]);
    }
    return DocTable(t.columns, rows, borders: t.borders);
  }

  Future<DocParagraph> _paragraph(DocParagraph p, double width) async {
    final style = p.inlines.whereType<DocText>().firstOrNull?.style;
    final look = style ?? p.markStyle;
    final room = math.max(20.0, width - p.indentLeft - p.indentRight);
    final out = <DocInline>[];
    // A list item's number goes in front of its text.
    final line = StringBuffer(p.label.isEmpty ? '' : '${p.label}  ');
    var rtl = false;
    Future<void> draw() async {
      final s = line.toString();
      line.clear();
      if (s.trim().isEmpty) return;
      rtl = rtl || intl.Bidi.detectRtlDirectionality(s);
      // Each piece well under a page, whatever the size of its letters.
      final fits = room / look.size * (pageHeight / look.size) / 3;
      final most = fits.clamp(1, 500).toInt();
      for (final (i, piece) in textPieces(s, most).indexed) {
        if (i > 0) out.add(const DocLineBreak());
        out.add(
          DocPicture(
            await PdfText.draw(
              piece,
              size: look.size,
              bold: look.bold,
              italic: look.italic,
              color: PdfColor.fromInt(0xFF000000 | (look.color ?? 0)),
              maxWidth: room,
              sharpness: sharpness,
            ),
          ),
        );
      }
    }

    for (final i in p.inlines) {
      switch (i) {
        case DocText(text: final t, style: final s):
          line.write(s.caps ? t.toUpperCase() : t);
        case DocLineBreak() || DocImage() || DocPicture():
          await draw();
          out.add(i);
      }
    }
    await draw();
    return DocParagraph(
      out,
      // Read from the right, it starts there.
      align: rtl && p.align == DocAlign.left ? DocAlign.right : p.align,
      indentLeft: p.indentLeft,
      indentRight: p.indentRight,
      spaceBefore: p.spaceBefore,
      spaceAfter: p.spaceAfter,
      lineSpacing: p.lineSpacing,
      markStyle: p.markStyle,
    );
  }
}
