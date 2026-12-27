import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_work.dart';
import '../../core/l10n/l10n.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/system_share.dart';
import '../../core/widgets/score_document.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/ink/ink_painter.dart';
import '../reader/annotation/ink/ink_text_metrics.dart';
import '../reader/annotation/layers/score_layers.dart';
import '../reader/annotation/stamps/stamp_images.dart';
import '../reader/marks/score_marks.dart';
import '../reader/settings/general_settings.dart';
import 'page_choice.dart';
import 'print_sheets.dart';
import 'score_package.dart';
import 'share_formats.dart';

/// [s]'s pages as you see them: each page rendered with its visible ink
/// on top, one image per page. Just [pages] when given, and just the ink on
/// [layers] (ids) instead of the visible ones.
Future<Uint8List> markedPdf(
  Score s, {
  PageRange? pages,
  Set<int>? layers,
}) async {
  final out = pw.Document(title: s.title, author: s.composer);
  await _addMarkedPages(out, s, pages: pages, layers: layers);
  return out.save();
}

/// Every score of [l] in order, as you see them (with markings), in one
/// PDF. Just the ink on [layers] (ids) when given.
Future<Uint8List> markedSetlistPdf(Setlist l, {Set<int>? layers}) async {
  final scores = l.scores;
  if (scores.isEmpty) throw StateError('The setlist is empty');
  final out = pw.Document(title: l.name);
  for (final s in scores) {
    await _addMarkedPages(out, s, layers: layers);
  }
  return out.save();
}

/// Adds [s]'s pages (or just [pages]) to [out], each with its visible ink
/// (or just the ink on [layers]) on top.
Future<void> _addMarkedPages(
  pw.Document out,
  Score s, {
  PageRange? pages,
  Set<int>? layers,
}) async {
  final doc = await openScoreDocument(s);
  final ink = ScoreInk.of(s.id);
  try {
    final all = doc.pages;
    final (:from, :to) = clampPages(
      pages ?? (from: 0, to: all.length - 1),
      all.length,
    );
    for (var i = from; i <= to; i++) {
      final page = all[i];
      final png = await pageWithInk(page, ink, i, layers: layers);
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

/// The longest side [pageWithInk] draws, in pixels: more than A3 has at 150
/// dpi. Some scans have pages of a point for every pixel, which would take
/// hundreds of MB each.
const _longestSide = 3500;

/// The size in pixels [pageWithInk] draws [page] at for [dpi].
({int width, int height}) inkPageSize(PdfPage page, double dpi) {
  final scale = math.min(
    dpi / 72,
    _longestSide / math.max(page.width, page.height),
  );
  return (
    width: math.max(1, (page.width * scale).round()),
    height: math.max(1, (page.height * scale).round()),
  );
}

/// Page [i] at about [dpi] (150 unless set, less for a huge page: see
/// [inkPageSize]) with its markings, as a PNG: boxes cut out of the music,
/// music pasted from other pages, then the visible ink (or just the ink on
/// [layers]) on top.
Future<Uint8List> pageWithInk(
  PdfPage page,
  ScoreInk ink,
  int i, {
  double dpi = 150,
  Set<int>? layers,
}) async {
  final (width: w, height: h) = inkPageSize(page, dpi);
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
  await _paintPrintedMarks(
    canvas,
    page,
    ScoreMarks.of(ink.id),
    i,
    Size(w.toDouble(), h.toDouble()),
  );
  final items = [
    for (final n in ink.drawOrder(ink.on(i), only: layers)) ink.on(i)[n],
  ];
  if (items.isNotEmpty) {
    // Painted once, so everything it draws has to be there.
    await StampImages.shared.ready([
      for (final i in items)
        if (i.kind == InkKind.stamp) i.text,
    ]);
    // The app's handwriting face is a stamp's too.
    await inkFontsReady([for (final i in items) i.style]);
    InkPainter(
      items: items,
      amount: GeneralSettings.shared.variableWidth.amount,
    ).paint(canvas, Size(w.toDouble(), h.toDouble()));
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
}) => AppWork.during(
  () => systemShare(
    ShareParams(
      files: [XFile.fromData(bytes, name: name, mimeType: mime)],
      fileNameOverrides: [name],
      sharePositionOrigin: origin,
    ),
  ),
);

/// Shares the file at [path] (named [name]) through the share sheet.
Future<ShareResult> shareFile(String path, String name, [String? mime]) async {
  var from = path;
  if (path.split(RegExp(r'[\\/]')).last != name) {
    // It goes out under the name it has on disk, whatever else is asked.
    final temp = await (await getTemporaryDirectory()).createTemp('share-');
    from = '${temp.path}/$name';
    await File(path).copy(from);
  }
  return systemShare(
    ShareParams(
      files: [XFile(from, name: name, mimeType: mime)],
      fileNameOverrides: [name],
    ),
  );
}

/// Shares the audio file at [path], called [title] in the app.
Future<void> shareAudioFile(String path, String title) =>
    shareFile(path, '${safeFileName(title)}${_extension(path)}');

/// ".mp3" of "a/b.mp3"; nothing without one.
String _extension(String path) =>
    RegExp(r'\.\w+$').firstMatch(path)?.group(0) ?? '';

/// The name of [s]'s file or print job: its title, and which [pages] when
/// it's only some of them.
String scoreFileName(AppLocalizations l10n, Score s, {PageRange? pages}) =>
    safeFileName(switch (pages) {
      null => s.title,
      (:final from, :final to) => l10n.sharePagesFileName(
        to - from + 1,
        s.title,
        '${from + 1}',
        '${to + 1}',
      ),
    });

/// Builds and shares [format] for a score (just its [pages], when given and
/// the format can) or a setlist; [l10n] words the text list. A marked PDF
/// has just the markings on [layers] (ids) when given.
Future<void> shareFormat(
  ShareFormat format, {
  required AppLocalizations l10n,
  Score? score,
  PageRange? pages,
  Set<int>? layers,
  Setlist? setlist,
}) async {
  switch (format) {
    case ShareFormat.markedPdf:
      await shareBytes(
        await markedPdf(score!, pages: pages, layers: layers),
        '${scoreFileName(l10n, score, pages: pages)}.pdf',
        'application/pdf',
      );
    case ShareFormat.cleanPdf:
      await shareBytes(
        await scorePdfBytes(score!, pages: pages),
        '${scoreFileName(l10n, score, pages: pages)}.pdf',
        'application/pdf',
      );
    case ShareFormat.encoreFile:
      await shareBytes(
        await scorePackage(score!),
        '${safeFileName(score.title)}.encorescore',
        'application/zip',
      );
    case ShareFormat.textList:
      await AppWork.during(
        () => systemShare(
          ShareParams(
            text: '${setlist!.name}\n\n${setlistAsText(l10n, setlist)}',
          ),
        ),
      );
    case ShareFormat.combinedPdf:
      await shareBytes(
        await combinedPdf(setlist!),
        '${safeFileName(setlist.name)}.pdf',
        'application/pdf',
      );
    case ShareFormat.package:
      await shareBytes(
        await setlistPackage(setlist!),
        '${safeFileName(setlist.name)}.encoresetlist',
        'application/zip',
      );
  }
}

/// Opens the system print dialog for [score] (just its [pages], when
/// given), or for every score of [setlist] when given, with their markings
/// (just those on [layers], when given) unless [markings] is false (the
/// Tools menu's Print).
Future<void> printScores({
  required AppLocalizations l10n,
  required Score score,
  PageRange? pages,
  Setlist? setlist,
  bool markings = true,
  Set<int>? layers,
}) {
  // Asked for again each time another paper is picked: made once.
  late final pdf = switch ((setlist, markings)) {
    (final l?, true) => markedSetlistPdf(l, layers: layers),
    (final l?, false) => combinedPdf(l),
    (null, true) => markedPdf(score, pages: pages, layers: layers),
    (null, false) => scorePdfBytes(score, pages: pages),
  };
  return Printing.layoutPdf(
    name: setlist?.name ?? scoreFileName(l10n, score, pages: pages),
    onLayout: (paper) async => fitToPaper(await pdf, paper),
  );
}

/// Paints page [i]'s boxes cut out of the music (in white) and the music
/// pasted onto it from other pages, on a canvas of [size].
Future<void> _paintPrintedMarks(
  Canvas canvas,
  PdfPage page,
  ScoreMarks marks,
  int i,
  Size size,
) async {
  final white = Paint()..color = Colors.white;
  for (final c in marks.cuts) {
    if (c.page != i) continue;
    canvas.drawRect(
      Rect.fromLTWH(
        c.rect.left * size.width,
        c.rect.top * size.height,
        c.rect.width * size.width,
        c.rect.height * size.height,
      ),
      white,
    );
  }
  final pages = page.document.pages;
  for (final p in marks.pastes) {
    if (p.page != i || p.from < 0 || p.from >= pages.length) continue;
    // At this page's scale: its source page as wide, as tall as that
    // page's own shape needs (as the reader draws it).
    final from = pages[p.from];
    final fullW = size.width;
    final fullH = size.width * from.height / from.width;
    final w = (p.rect.width * fullW).round();
    // (No further than this page: one from a long, narrow page may go far
    // past its end.)
    final h = math.min(
      (p.rect.height * fullH).round(),
      ((1 - p.at.dy) * size.height).ceil(),
    );
    if (w <= 0 || h <= 0) continue;
    final img = await from.render(
      x: (p.rect.left * fullW).round(),
      y: (p.rect.top * fullH).round(),
      width: w,
      height: h,
      fullWidth: fullW,
      fullHeight: fullH,
      backgroundColor: 0xFFFFFFFF,
    );
    if (img == null) continue;
    final clip = await _toImage(img.pixels, img.width, img.height);
    img.dispose();
    canvas.drawImage(
      clip,
      Offset(p.at.dx * size.width, p.at.dy * size.height),
      Paint(),
    );
    clip.dispose();
  }
}

/// [name] as a file can be called on every system.
String safeFileName(String name) => name
    // A line break, as in a title of two lines.
    .replaceAll(RegExp(r'\s*[\x00-\x1F]+\s*'), ' ')
    .replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
