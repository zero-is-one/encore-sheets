import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Text drawn by the system, for a PDF: its pixels (RGBA), and its size on
/// the page in points.
typedef TextPicture = ({
  Uint8List rgba,
  int pixelWidth,
  int pixelHeight,
  double width,
  double height,
});

/// The bundled fonts text is printed with in PDFs the app makes (all SIL
/// OFL): Roboto, Roboto Mono, and Inter for symbols they lack. They hold
/// the Latin, Greek and Cyrillic alphabets. Text in other scripts is drawn
/// with the system's fonts instead, as a picture ([draw]).
class PdfText {
  PdfText._(this.fonts, this._drawable);

  final PdfTextFonts fonts;

  /// The characters every face can print.
  final Set<int> _drawable;

  static Future<PdfText>? _loading;

  /// Loads the fonts once (again after a failed load).
  static Future<PdfText> load() async {
    try {
      return await (_loading ??= _load());
    } on Object {
      _loading = null;
      rethrow;
    }
  }

  static Future<PdfText> _load() async {
    const notes = 'assets/fonts/notes';
    final data = [
      for (final f in const [
        'roboto/Roboto-Regular',
        'roboto/Roboto-Bold',
        'roboto/Roboto-Italic',
        'robotomono/RobotoMono-Regular',
        'robotomono/RobotoMono-Bold',
        'inter/Inter-Regular',
      ])
        await rootBundle.load('$notes/$f.ttf'),
    ];
    Set<int> has(ByteData d) => {...TtfParser(d).charToGlyphIndexMap.keys};
    final symbols = has(data.last);
    final drawable = has(data.first);
    for (final d in data.sublist(1, 5)) {
      drawable.retainAll(has(d));
    }
    final [sans, bold, italic, mono, monoBold, inter] = [
      for (final d in data) pw.Font.ttf(d),
    ];
    return PdfText._((
      sans: sans,
      sansBold: bold,
      sansItalic: italic,
      mono: mono,
      monoBold: monoBold,
      symbols: inter,
    ), drawable.union(symbols));
  }

  /// Whether the bundled fonts can print [s]. Accents apart from their
  /// letter would land beside it.
  bool covers(String s) => s.runes.every(
    (c) => c < 0x20 || (_drawable.contains(c) && !(c >= 0x300 && c <= 0x36F)),
  );

  /// [s] as a widget: printed, or a picture where the fonts can't.
  Future<pw.Widget> widget(
    String s, {
    double size = 12,
    bool bold = false,
    PdfColor color = PdfColors.black,
    double maxWidth = double.infinity,
  }) async => covers(s)
      ? pw.Text(
          s,
          style: pw.TextStyle(
            font: bold ? fonts.sansBold : fonts.sans,
            fontFallback: [fonts.symbols],
            fontSize: size,
            color: color,
          ),
        )
      : pictureOf(
          await draw(
            s,
            size: size,
            bold: bold,
            color: color,
            maxWidth: maxWidth,
          ),
        );

  /// [s] drawn with the system's fonts, wrapped at [maxWidth] points. With
  /// [chords], those are printed bold over it, each above the character its
  /// own column names.
  static Future<TextPicture> draw(
    String s, {
    double size = 12,
    bool bold = false,
    bool italic = false,
    PdfColor color = PdfColors.black,
    double maxWidth = double.infinity,
    String chords = '',
    double sharpness = 3,
  }) async {
    final ink = ui.Color(color.toInt() | 0xFF000000);
    final text = _laidOut(
      s,
      size: size,
      bold: bold,
      italic: italic,
      color: ink,
      maxWidth: maxWidth,
    );
    final over = <(ui.Paragraph, double)>[];
    var end = 0.0;
    for (final m in RegExp(r'\S+').allMatches(chords)) {
      final p = _laidOut(m[0]!, size: size, bold: true, color: ink);
      final x = math.max(end, _columnAt(text, s, m.start, size));
      over.add((p, x));
      end = x + p.width + size / 2;
    }
    final top = over.isEmpty ? 0.0 : over.first.$1.height;
    final width = math.max(text.width, end);
    final height = top + text.height;

    // [sharpness] pixels a point, but never a picture too large to make.
    final scale = math.min(sharpness, 8000 / math.max(width, height));
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)..scale(scale);
    for (final (p, x) in over) {
      canvas.drawParagraph(p, ui.Offset(x, 0));
    }
    canvas.drawParagraph(text, ui.Offset(0, top));
    final picture = recorder.endRecording();
    final w = math.max(1, (width * scale).ceil());
    final h = math.max(1, (height * scale).ceil());
    final image = await picture.toImage(w, h);
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      return (
        rgba: data!.buffer.asUint8List(),
        pixelWidth: w,
        pixelHeight: h,
        width: width,
        height: height,
      );
    } finally {
      image.dispose();
      picture.dispose();
      text.dispose();
      for (final (p, _) in over) {
        p.dispose();
      }
    }
  }

  static ui.Paragraph _laidOut(
    String s, {
    required double size,
    required ui.Color color,
    bool bold = false,
    bool italic = false,
    double maxWidth = double.infinity,
  }) {
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              textDirection: intl.Bidi.detectRtlDirectionality(s)
                  ? ui.TextDirection.rtl
                  : ui.TextDirection.ltr,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              fontSize: size,
              color: color,
              fontWeight: bold ? ui.FontWeight.bold : null,
              fontStyle: italic ? ui.FontStyle.italic : null,
            ),
          )
          ..addText(s);
    final p = builder.build()
      ..layout(const ui.ParagraphConstraints(width: double.infinity));
    // As wide as the text, so one read from the right starts there.
    final width = math.min(maxWidth, p.maxIntrinsicWidth.ceilToDouble());
    return p..layout(ui.ParagraphConstraints(width: width));
  }

  /// Where character [column] of [s] starts in [text], also past its end.
  static double _columnAt(
    ui.Paragraph text,
    String s,
    int column,
    double size,
  ) {
    if (column >= s.length) return text.width + (column - s.length) * size * .6;
    final box = text.getBoxesForRange(column, column + 1).firstOrNull;
    return box?.start ?? 0;
  }
}

/// The faces of [PdfText]. They can be sent to another isolate.
typedef PdfTextFonts = ({
  pw.Font sans,
  pw.Font sansBold,
  pw.Font sansItalic,
  pw.Font mono,
  pw.Font monoBold,
  pw.Font symbols,
});

/// [p] on the page at its own size, or smaller where that doesn't fit.
pw.Widget pictureOf(TextPicture p) => pw.Image(
  pw.RawImage(bytes: p.rgba, width: p.pixelWidth, height: p.pixelHeight),
  width: p.width,
  height: p.height,
  alignment: pw.Alignment.centerLeft,
);
