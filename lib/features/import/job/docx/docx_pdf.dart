import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/pdf/pdf_text.dart';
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

/// [text] with flats and sharps as "b" and "#" ("B♭7" → "Bb7"): no
/// bundled font the PDF can embed has them. Marks that only steer how text
/// is laid out go, as they'd print as empty boxes.
String printableText(String text) => text
    .replaceAll('♭', 'b')
    .replaceAll('♯', '#')
    .replaceAll(RegExp('[\u00AD\u200B-\u200F\u202A-\u202E\u2060\uFEFF]'), '');

/// The room for text in each cell of [row], a row of [t] printed in a
/// text [width].
List<double> cellWidths(DocTable t, List<DocCell> row, double width) {
  final total = t.columns.fold(0.0, (a, b) => a + b);
  if (total <= 0) return [for (final _ in row) width];
  final tableWidth = math.min(width, total);
  final out = <double>[];
  var col = 0;
  for (final cell in row) {
    final end = math.min(t.columns.length, col + cell.span);
    final share = t.columns
        .sublist(math.min(col, end), end)
        .fold(0.0, (a, b) => a + b);
    col = end;
    out.add(math.max(20.0, tableWidth * share / total - 10));
  }
  return out;
}

/// Single line spacing, as a multiple of the font size.
const _single = 1.17;

/// Text that runs on over pages. Its own block of the page ([alone]), it
/// says so when it can't: a line taller than a page would otherwise be
/// tried on one new page after another for ever (the pdf package only
/// checks for that in debug builds).
class _Flowing extends pw.RichText {
  _Flowing({required super.text, required this.alone, super.textAlign})
    : super(overflow: pw.TextOverflow.span);

  final bool alone;

  /// The first piece of text of the last try, and how many tries began
  /// there. A few are normal: near the end of a page, then on the next,
  /// and again to place it.
  var _from = -1;
  var _tries = 0;

  @override
  void layout(
    pw.Context context,
    pw.BoxConstraints constraints, {
    bool parentUsesSize = false,
  }) {
    // Each new page starts with a try without a limit.
    if (alone && !constraints.hasBoundedHeight) {
      final from = (saveContext() as pw.RichTextContext).spanStart;
      _tries = from == _from ? _tries + 1 : 0;
      _from = from;
      if (_tries > 10) throw const PdfTooBigPageException('Line too tall');
    }
    super.layout(context, constraints, parentUsesSize: parentUsesSize);
  }
}

class _Printer {
  _Printer(this.fonts, this.pageHeight, {required this.simple});

  final DocxFonts fonts;
  final double pageHeight;
  final bool simple;

  List<pw.Widget> block(DocBlock b, double width, {bool top = false}) =>
      switch (b) {
        DocParagraph() => [paragraph(b, width, alone: top)],
        DocPageBreak() => [if (top) pw.NewPage()],
        DocTable() => simple ? flatTable(b, width) : table(b, width),
      };

  pw.Widget paragraph(DocParagraph p, double width, {required bool alone}) {
    final textWidth = math.max(20.0, width - p.indentLeft - p.indentRight);
    final mark = p.markStyle;
    final size = fontSize(
      p.inlines.whereType<DocText>().firstOrNull?.style ?? mark,
    );
    final spaceBefore = space(p.spaceBefore);
    final spaceAfter = space(p.spaceAfter);
    final hasLabel = p.label.isNotEmpty;
    final hanging = p.firstLine < 0 ? -p.firstLine : 18.0;
    final labelWidth = math.max(hanging, p.label.length * mark.size * 0.6 + 4);
    final spans = <pw.InlineSpan>[
      if (p.firstLine > 0 && !hasLabel)
        pw.WidgetSpan(child: pw.SizedBox(width: p.firstLine, height: 1)),
      if (hasLabel && simple)
        pw.TextSpan(text: '${printableText(p.label)}  ', style: style(mark)),
      for (final i in p.inlines)
        switch (i) {
          DocText(:final text, style: final s) => pw.TextSpan(
            text: printableText(s.caps ? text.toUpperCase() : text),
            style: style(s),
            baseline: switch (s.vertical) {
              DocVertical.superscript => s.size * 0.33,
              DocVertical.subscript => -s.size * 0.15,
              DocVertical.baseline => 0,
            },
          ),
          DocLineBreak() => pw.TextSpan(text: '\n', style: style(mark)),
          DocImage() => pw.WidgetSpan(
            child: image(i, textWidth, pageHeight - spaceBefore - spaceAfter),
          ),
          DocPicture(:final picture) => pw.WidgetSpan(
            child: drawn(
              picture,
              textWidth,
              pageHeight - spaceBefore - spaceAfter,
            ),
          ),
        },
    ];
    final pw.Widget body;
    if (p.isEmpty && !hasLabel) {
      body = pw.SizedBox(height: fontSize(mark) * _single * p.lineSpacing);
    } else {
      body = _Flowing(
        alone: alone && (!hasLabel || simple),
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
      );
    }
    final labelled = hasLabel && !simple;
    return pw.Padding(
      padding: pw.EdgeInsets.only(
        left: labelled ? math.max(0, p.indentLeft - labelWidth) : p.indentLeft,
        right: p.indentRight,
        top: spaceBefore,
        bottom: spaceAfter,
      ),
      child: labelled
          ? pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: labelWidth,
                  child: pw.Text(printableText(p.label), style: style(mark)),
                ),
                pw.Expanded(child: body),
              ],
            )
          : body,
    );
  }

  /// [s]'s size. In a simple layout, never so large that a line of it
  /// wouldn't fit on a page.
  double fontSize(DocRunStyle s) =>
      simple ? math.min(s.size, pageHeight / 8) : s.size;

  /// Space above or below a paragraph, likewise.
  double space(double points) =>
      simple ? math.min(points, pageHeight / 8) : points;

  pw.TextStyle style(DocRunStyle s) => pw.TextStyle(
    font: fonts.font(s),
    fontFallback: fonts.fallback,
    fontSize: fontSize(s) * (s.vertical == DocVertical.baseline ? 1 : 0.65),
    color: s.color == null ? null : PdfColor.fromInt(0xFF000000 | s.color!),
    background: s.highlight == null
        ? null
        : pw.BoxDecoration(color: PdfColor.fromInt(0xFF000000 | s.highlight!)),
    decoration: pw.TextDecoration.combine([
      if (s.underline) pw.TextDecoration.underline,
      if (s.strike) pw.TextDecoration.lineThrough,
    ]),
  );

  /// A picture at its size, shrunk to fit [width] and [height], with
  /// some room for the line it's on.
  pw.Widget image(DocImage i, double width, double height) {
    final most = height * (simple ? 0.8 : 0.95);
    final scale = math.min(1.0, math.min(width / i.width, most / i.height));
    final (w, h) = (i.width * scale, i.height * scale);
    pw.Widget whole(double w, double h) => pw.Image(
      pw.MemoryImage(i.bytes),
      width: w,
      height: h,
      fit: pw.BoxFit.fill,
    );
    final crop = i.crop;
    if (crop == null) return whole(w, h);
    // The whole picture, so big that the part shown fills the box.
    final fullW = w / (1 - crop.left - crop.right);
    final fullH = h / (1 - crop.top - crop.bottom);
    return pw.SizedBox(
      width: w,
      height: h,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: -crop.left * fullW,
            bottom: -crop.bottom * fullH,
            child: whole(fullW, fullH),
          ),
        ],
      ),
    );
  }

  /// Text drawn beforehand ([DocPicture]), likewise.
  pw.Widget drawn(TextPicture p, double width, double height) {
    final most = height * (simple ? 0.8 : 0.95);
    final scale = math.min(1.0, math.min(width / p.width, most / p.height));
    return pw.Image(
      pw.RawImage(bytes: p.rgba, width: p.pixelWidth, height: p.pixelHeight),
      width: p.width * scale,
      height: p.height * scale,
      fit: pw.BoxFit.fill,
    );
  }

  /// One widget per row, so a page can break between rows but not inside
  /// one: a row taller than a page doesn't fit, and is printed simply.
  List<pw.Widget> table(DocTable t, double width) {
    final total = t.columns.fold(0.0, (a, b) => a + b);
    if (total <= 0) return flatTable(t, width);
    // As wide as the document says, up to the text width.
    final tableWidth = math.min(width, total);
    return [
      for (final row in t.rows)
        pw.Inseparable(
          child: pw.SizedBox(
            width: tableWidth,
            child: tableRow(t, row, tableWidth),
          ),
        ),
    ];
  }

  pw.Widget tableRow(DocTable t, List<DocCell> row, double width) {
    final insides = cellWidths(t, row, width);
    final widths = <int, pw.TableColumnWidth>{};
    final cells = <pw.Widget>[];
    var col = 0;
    for (final (i, cell) in row.indexed) {
      final end = math.min(t.columns.length, col + cell.span);
      final share = t.columns
          .sublist(math.min(col, end), end)
          .fold(0.0, (a, b) => a + b);
      col = end;
      widths[cells.length] = pw.FlexColumnWidth(math.max(share, 1));
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [for (final b in cell.blocks) ...block(b, insides[i])],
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
