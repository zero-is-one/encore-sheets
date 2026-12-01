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
import '../reader/score_view/score_page.dart';
import 'score_package.dart';
import 'share_formats.dart';

/// [s]'s pages as you see them: each page rendered with its visible ink
/// on top, one image per page.
Future<Uint8List> markedPdf(Score s) async {
  final doc = await openScoreDocument(s);
  final ink = ScoreInk.of(s.id);
  final out = pw.Document(title: s.title, author: s.composer);
  try {
    for (final (i, page) in doc.pages.indexed) {
      final png = await _pageWithInk(page, ink, i);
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
  return out.save();
}

/// Page [i] at about 150 dpi, with the ink of the reader's page box drawn
/// over it in the same place (the box is US Letter, the page centred in
/// it).
Future<Uint8List> _pageWithInk(PdfPage page, ScoreInk ink, int i) async {
  const scale = 150 / 72;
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
    // The reader's page box: Letter-shaped, the page fitted inside it.
    const box = ScorePage.aspectRatio;
    final pageRatio = w / h;
    final Size boxSize;
    final Offset origin;
    if (pageRatio > box) {
      boxSize = Size(w.toDouble(), w / box);
      origin = Offset(0, -(boxSize.height - h) / 2);
    } else {
      boxSize = Size(h * box, h.toDouble());
      origin = Offset(-(boxSize.width - w) / 2, 0);
    }
    canvas
      ..save()
      ..translate(origin.dx, origin.dy);
    InkPainter(items: items).paint(canvas, boxSize);
    canvas.restore();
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

/// Days an editable score's share stays openable, by [shareExpiries] index
/// (null: never expires).
int? expiryDays(int index) => const [null, 1, 7, 30][index];

/// Builds and shares [format] for a score or a setlist; [l10n] words the
/// text list.
Future<void> shareFormat(
  ShareFormat format, {
  required AppLocalizations l10n,
  Score? score,
  Setlist? setlist,
  int expiry = 0,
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
    case ShareFormat.editable:
      final days = expiryDays(expiry);
      final bytes = await scorePackage(
        score!,
        expires: days == null ? null : DateTime.now().add(Duration(days: days)),
      );
      await shareBytes(
        bytes,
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

/// Opens the system print dialog for a score (as you see it) or a
/// setlist (every score, clean).
Future<void> printShared({Score? score, Setlist? setlist}) =>
    Printing.layoutPdf(
      name: score?.title ?? setlist!.name,
      onLayout: (_) => score != null ? markedPdf(score) : combinedPdf(setlist!),
    );
