import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/widgets/score_document.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/ink/ink_painter.dart';
import '../reader/marks/page_space.dart';
import '../reader/marks/score_marks.dart';
import 'score_package.dart';
import 'share_formats.dart';

/// [s]'s pages as you see them: each page rendered with its visible ink
/// on top, one image per page.
Future<Uint8List> markedPdf(Score s) async {
  final out = pw.Document(title: s.title, author: s.composer);
  await _addMarkedPages(out, s);
  return out.save();
}

/// Every score of [l] in order, as you see them (with markings), in one
/// PDF.
Future<Uint8List> markedSetlistPdf(Setlist l) async {
  final scores = l.scores;
  if (scores.isEmpty) throw StateError('The setlist is empty');
  final out = pw.Document(title: l.name);
  for (final s in scores) {
    await _addMarkedPages(out, s);
  }
  return out.save();
}

/// Adds [s]'s pages to [out], each with its visible ink on top.
Future<void> _addMarkedPages(pw.Document out, Score s) async {
  final doc = await openScoreDocument(s);
  final ink = ScoreInk.of(s.id);
  // Ink saved the old way is put on the pages first.
  await toPageSpace(doc, ink, ScoreMarks.of(s.id));
  try {
    for (final (i, page) in doc.pages.indexed) {
      final png = await pageWithInk(page, ink, i);
      out.addPage(
        pw.Page(
          pageFormat: pw_pdf.PdfPageFormat(page.width, page.height),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.fill),
        ),
      );
    }
  } finally {
    await doc.dispose();
  }
}

/// Page [i] at about [dpi] (150 unless set), with its visible ink drawn
/// over it, as a PNG.
Future<Uint8List> pageWithInk(
  PdfPage page,
  ScoreInk ink,
  int i, {
  double dpi = 150,
}) async {
  final scale = dpi / 72;
  final w = (page.width * scale).round();
  final h = (page.height * scale).round();
  final img = await page.render(
    fullWidth: w.toDouble(),
    fullHeight: h.toDouble(),
    backgroundColor: 0xFFFFFFFF,
  );
  if (img == null) throw StateError('Could not draw page ${i + 1}');
  final decoded = await _toImage(img.pixels, img.width, img.height);
  img.dispose();
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec)..drawImage(decoded, Offset.zero, Paint());
  final items = [
    for (final it in ink.on(i))
      if (layerVisible(it.layer)) it,
  ];
  if (items.isNotEmpty) {
    InkPainter(items: items).paint(canvas, Size(w.toDouble(), h.toDouble()));
  }
  final picture = rec.endRecording();
  final out = await picture.toImage(w, h);
  final bytes = await out.toByteData(format: ui.ImageByteFormat.png);
  decoded.dispose();
  out.dispose();
  return bytes!.buffer.asUint8List();
}

Future<ui.Image> _toImage(Uint8List bgra, int w, int h) {
  final c = ui.ImmutableBuffer.fromUint8List(bgra);
  return c.then((buffer) async {
    final desc = ui.ImageDescriptor.raw(
      buffer,
      width: w,
      height: h,
      pixelFormat: ui.PixelFormat.bgra8888,
    );
    final codec = await desc.instantiateCodec();
    final frame = await codec.getNextFrame();
    return frame.image;
  });
}

/// Every score of [l] in order, in one PDF (no markings).
Future<Uint8List> combinedPdf(Setlist l) async {
  final scores = l.scores;
  if (scores.isEmpty) throw StateError('The setlist is empty');
  return assemblePdf(scores.first, [
    for (final s in scores)
      for (var p = 1; p <= s.pages; p++)
        (source: 'score:${s.id}', page: p, quarterTurns: 0),
  ]);
}

/// Hands [bytes] to the system share sheet as [name].
Future<void> shareBytes(
  Uint8List bytes,
  String name,
  String mime, {
  Rect? origin,
}) => SharePlus.instance.share(
  ShareParams(
    files: [XFile.fromData(bytes, name: name, mimeType: mime)],
    fileNameOverrides: [name],
    sharePositionOrigin: origin,
  ),
);

/// Shares the file at [path] (named [name]) through the share sheet.
Future<void> shareFile(String path, String name, String mime) =>
    SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, name: name, mimeType: mime)],
        fileNameOverrides: [name],
      ),
    );

/// Builds and shares [format] for a score or a setlist; [l10n] words the
/// text list.
Future<void> shareFormat(
  ShareFormat format, {
  required AppLocalizations l10n,
  Score? score,
  Setlist? setlist,
}) async {
  String safe(String name) => name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
  switch (format) {
    case ShareFormat.markedPdf:
      await shareBytes(
        await markedPdf(score!),
        '${safe(score.title)}.pdf',
        'application/pdf',
      );
    case ShareFormat.cleanPdf:
      await shareBytes(
        await scorePdfBytes(score!),
        '${safe(score.title)}.pdf',
        'application/pdf',
      );
    case ShareFormat.encoreFile:
      await shareBytes(
        await scorePackage(score!),
        '${safe(score.title)}.encorescore',
        'application/zip',
      );
    case ShareFormat.textList:
      await SharePlus.instance.share(
        ShareParams(
          text: '${setlist!.name}\n\n${setlistAsText(l10n, setlist)}',
        ),
      );
    case ShareFormat.combinedPdf:
      await shareBytes(
        await combinedPdf(setlist!),
        '${safe(setlist.name)}.pdf',
        'application/pdf',
      );
    case ShareFormat.package:
      await shareBytes(
        await setlistPackage(setlist!),
        '${safe(setlist.name)}.encoresetlist',
        'application/zip',
      );
  }
}

/// Opens the system print dialog for [score], or for every score of
/// [setlist] when given, with their markings unless [markings] is false
/// (the Tools menu's Print).
Future<void> printScores({
  required Score score,
  Setlist? setlist,
  bool markings = true,
}) => Printing.layoutPdf(
  name: setlist?.name ?? score.title,
  onLayout: (_) => switch ((setlist, markings)) {
    (final l?, true) => markedSetlistPdf(l),
    (final l?, false) => combinedPdf(l),
    (null, true) => markedPdf(score),
    (null, false) => scorePdfBytes(score),
  },
);
