import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'docx_model.dart';

/// The bundled fonts a Word document prints with (all SIL OFL): Roboto
/// for sans fonts, Lora for serif ones and Roboto Mono for monospaced,
/// with Inter for arrows, shapes and bullets they lack.
class DocxFonts {
  DocxFonts._(this._faces, this._symbols);

  final Map<(DocFace, bool, bool), pw.Font> _faces;
  final pw.Font _symbols;

  static Future<DocxFonts>? _loading;

  /// Loads them once (again after a failed load).
  static Future<DocxFonts> load() async {
    try {
      return await (_loading ??= _load());
    } on Object {
      _loading = null;
      rethrow;
    }
  }

  static Future<DocxFonts> _load() async {
    const files = {
      DocFace.sans: 'assets/fonts/notes/roboto/Roboto',
      DocFace.serif: 'assets/fonts/notes/lora/Lora',
      DocFace.mono: 'assets/fonts/notes/robotomono/RobotoMono',
    };
    final faces = <(DocFace, bool, bool), pw.Font>{};
    for (final MapEntry(key: face, value: base) in files.entries) {
      for (final bold in [false, true]) {
        for (final italic in [false, true]) {
          final weight = switch ((bold, italic)) {
            (false, false) => 'Regular',
            (true, false) => 'Bold',
            (false, true) => 'Italic',
            (true, true) => 'BoldItalic',
          };
          final data = await rootBundle.load('$base-$weight.ttf');
          faces[(face, bold, italic)] = pw.Font.ttf(data);
        }
      }
    }
    final symbols = await rootBundle.load(
      'assets/fonts/notes/inter/Inter-Regular.ttf',
    );
    return DocxFonts._(faces, pw.Font.ttf(symbols));
  }

  pw.Font font(DocRunStyle s) => _faces[(s.face, s.bold, s.italic)]!;

  /// Drawn with when a face lacks a character.
  List<pw.Font> get fallback => [_symbols];
}

/// [doc] printed as a PDF on its own page size and margins. A layout
/// that doesn't fit (a table cell or list item taller than a page) is
/// printed again more simply: cells one after another, labels inline.
Future<Uint8List> docxPdf(DocxDocument doc, DocxFonts fonts) async {
  try {
    return await _print(doc, fonts, simple: false);
  } on Object {
    return _print(doc, fonts, simple: true);
  }
}

Future<Uint8List> _print(
  DocxDocument doc,
  DocxFonts fonts, {
  required bool simple,
}) {
  final m = doc.margins;
  final format = PdfPageFormat(
    doc.pageWidth,
    doc.pageHeight,
    marginLeft: m.left,
    marginTop: m.top,
    marginRight: m.right,
    marginBottom: m.bottom,
  );
  final r = _Printer(fonts, format.availableHeight, simple: simple);
  final width = format.availableWidth;
  final pdf = pw.Document(title: doc.title.isEmpty ? null : doc.title)
    ..addPage(
      pw.MultiPage(
        pageFormat: format,
        maxPages: 2000,
        build: (_) => [
          for (final b in doc.blocks) ...r.block(b, width, top: true),
          if (doc.blocks.isEmpty) pw.SizedBox(),
        ],
      ),
    );
  return pdf.save();
}

/// Single line spacing, as a multiple of the font size.
const _single = 1.17;

class _Printer {
  _Printer(this.fonts, this.pageHeight, {required this.simple});

  final DocxFonts fonts;
  final double pageHeight;
  final bool simple;

  List<pw.Widget> block(DocBlock b, double width, {bool top = false}) =>
      switch (b) {
        DocParagraph() => [paragraph(b, width)],
        DocPageBreak() => [if (top) pw.NewPage()],
        DocTable() => simple ? flatTable(b, width) : table(b, width),
      };

  pw.Widget paragraph(DocParagraph p, double width) {
    final textWidth = math.max(20.0, width - p.indentLeft - p.indentRight);
    final mark = p.markStyle;
    final size = switch (p.inlines.whereType<DocText>().firstOrNull) {
      final t? => t.style.size,
      null => mark.size,
    };
    final hasLabel = p.label.isNotEmpty;
    final hanging = p.firstLine < 0 ? -p.firstLine : 18.0;
    final labelWidth = math.max(hanging, p.label.length * mark.size * 0.6 + 4);
    final spans = <pw.InlineSpan>[
      if (p.firstLine > 0 && !hasLabel)
        pw.WidgetSpan(child: pw.SizedBox(width: p.firstLine, height: 1)),
      if (hasLabel && simple)
        pw.TextSpan(text: '${p.label}  ', style: style(mark)),
      for (final i in p.inlines)
        switch (i) {
          DocText(:final text, style: final s) => pw.TextSpan(
            text: printable(s.caps ? text.toUpperCase() : text),
            style: style(s),
            baseline: switch (s.vertical) {
              DocVertical.superscript => s.size * 0.33,
              DocVertical.subscript => -s.size * 0.15,
              DocVertical.baseline => 0,
            },
          ),
          DocLineBreak() => pw.TextSpan(text: '\n', style: style(mark)),
          DocImage() => pw.WidgetSpan(child: image(i, textWidth)),
        },
    ];
    final pw.Widget body;
    if (p.isEmpty && !hasLabel) {
      body = pw.SizedBox(height: mark.size * _single * p.lineSpacing);
    } else {
      body = pw.RichText(
        text: pw.TextSpan(
          children: spans,
          style: pw.TextStyle(
            font: fonts.font(mark),
            fontFallback: fonts.fallback,
            fontSize: size,
            lineSpacing: math.max(0, (p.lineSpacing - 1) * size * _single),
          ),
        ),
        textAlign: switch (p.align) {
          DocAlign.left => pw.TextAlign.left,
          DocAlign.center => pw.TextAlign.center,
          DocAlign.right => pw.TextAlign.right,
          DocAlign.justify => pw.TextAlign.justify,
        },
        overflow: pw.TextOverflow.span,
      );
    }
    final labelled = hasLabel && !simple;
    return pw.Padding(
      padding: pw.EdgeInsets.only(
        left: labelled ? math.max(0, p.indentLeft - labelWidth) : p.indentLeft,
        right: p.indentRight,
        top: p.spaceBefore,
        bottom: p.spaceAfter,
      ),
      child: labelled
          ? pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: labelWidth,
                  child: pw.Text(p.label, style: style(mark)),
                ),
                pw.Expanded(child: body),
              ],
            )
          : body,
    );
  }

  /// [text] with flats and sharps as "b" and "#" ("B♭7" → "Bb7"): no
  /// bundled font the PDF can embed has them.
  static String printable(String text) =>
      text.replaceAll('♭', 'b').replaceAll('♯', '#');

  pw.TextStyle style(DocRunStyle s) => pw.TextStyle(
    font: fonts.font(s),
    fontFallback: fonts.fallback,
    fontSize: s.vertical == DocVertical.baseline ? s.size : s.size * 0.65,
    color: s.color == null ? null : PdfColor.fromInt(0xFF000000 | s.color!),
    background: s.highlight == null
        ? null
        : pw.BoxDecoration(color: PdfColor.fromInt(0xFF000000 | s.highlight!)),
    decoration: pw.TextDecoration.combine([
      if (s.underline) pw.TextDecoration.underline,
      if (s.strike) pw.TextDecoration.lineThrough,
    ]),
  );

  /// A picture at its size, shrunk to fit [width] and a page.
  pw.Widget image(DocImage i, double width) {
    final scale = math.min(
      1.0,
      math.min(width / i.width, pageHeight * 0.95 / i.height),
    );
    return pw.Image(
      pw.MemoryImage(i.bytes),
      width: i.width * scale,
      height: i.height * scale,
      fit: pw.BoxFit.fill,
    );
  }

  /// One widget per row, so a page can break between rows.
  List<pw.Widget> table(DocTable t, double width) {
    final total = t.columns.fold(0.0, (a, b) => a + b);
    if (total <= 0) return flatTable(t, width);
    // As wide as the document says, up to the text width.
    final tableWidth = math.min(width, total);
    return [
      for (final row in t.rows)
        pw.SizedBox(
          width: tableWidth,
          child: tableRow(t, row, tableWidth, total),
        ),
    ];
  }

  pw.Widget tableRow(
    DocTable t,
    List<DocCell> row,
    double width,
    double total,
  ) {
    final widths = <int, pw.TableColumnWidth>{};
    final cells = <pw.Widget>[];
    var col = 0;
    for (final cell in row) {
      final end = math.min(t.columns.length, col + cell.span);
      final share = t.columns
          .sublist(math.min(col, end), end)
          .fold(0.0, (a, b) => a + b);
      col = end;
      widths[cells.length] = pw.FlexColumnWidth(math.max(share, 1));
      final cellWidth = math.max(20.0, width * share / total - 10);
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [for (final b in cell.blocks) ...block(b, cellWidth)],
          ),
        ),
      );
    }
    if (col < t.columns.length) {
      final rest = t.columns.sublist(col).fold(0.0, (a, b) => a + b);
      widths[cells.length] = pw.FlexColumnWidth(math.max(rest, 1));
      cells.add(pw.SizedBox());
    }
    return pw.Table(
      border: t.borders ? pw.TableBorder.all(width: 0.5) : null,
      columnWidths: widths,
      children: [pw.TableRow(children: cells)],
    );
  }

  /// The cells' contents one after another, for a table that won't fit.
  List<pw.Widget> flatTable(DocTable t, double width) => [
    for (final row in t.rows)
      for (final cell in row)
        for (final b in cell.blocks) ...block(b, width, top: true),
  ];
}
