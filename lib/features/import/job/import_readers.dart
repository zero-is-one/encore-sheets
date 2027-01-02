import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library_import.dart';
import '../../../core/text_file.dart';
import '../../reader/marks/page_analysis.dart';
import 'chordpro.dart';
import 'docx/docx_model.dart';
import 'docx/docx_parse.dart';
import 'docx/docx_pdf.dart';
import 'docx/docx_pictures.dart';
import 'import_fingerprints.dart';
import 'import_report.dart';
import 'import_units.dart';
import 'notation/notation_pdf.dart';
import 'pdf_title.dart';

/// A unit read and turned into a PDF, ready to add to the library.
class ReadUnit {
  const ReadUnit({
    required this.pdf,
    required this.fingerprint,
    this.title = '',
    this.composer = '',
    this.original = false,
  });

  final Uint8List pdf;

  /// Of the files as picked (see [ImportFingerprints]).
  final String fingerprint;

  /// A title and composer found inside the file ('' : none).
  final String title;
  final String composer;

  /// [pdf] is the picked file itself (not made from images or text).
  final bool original;
}

/// Reads [unit]'s files into PDFs: one, or for an ABC book one per tune.
/// [pdfTitles]: take a PDF's own title. [onLeftOut] hears how many of a
/// book's tunes couldn't be read. Throws [ImportFailure] for files that
/// can't make a score.
Future<List<ReadUnit>> readUnits(
  ImportUnit unit, {
  bool pdfTitles = false,
  void Function(int tunes)? onLeftOut,
}) async {
  final bytes = [for (final f in unit.files) await f.readAsBytes()];
  if (bytes.any((b) => b.isEmpty)) {
    throw const ImportFailure(ImportProblem.empty);
  }
  final fingerprint = await ImportFingerprints.ofAsync(bytes);
  if (unit.kind != ImportKind.notation) {
    return [await _read(unit, bytes, fingerprint, pdfTitles: pdfTitles)];
  }
  final List<Engraved> scores;
  final int leftOut;
  try {
    (:scores, :leftOut) = await engraveNotation(unit.name, bytes.single);
  } on FormatException {
    throw const ImportFailure(ImportProblem.unreadable);
  }
  if (leftOut > 0) onLeftOut?.call(leftOut);
  return [
    for (final s in scores)
      ReadUnit(
        pdf: s.pdf,
        // Per tune in an ABC book, so a tune imported before (alone or
        // from another book) is found as a duplicate.
        fingerprint: scores.length > 1 && s.source != null
            ? ImportFingerprints.of([utf8.encode(s.source!)])
            : fingerprint,
        title: s.title,
        composer: s.composer,
      ),
  ];
}

/// Reads one unit that isn't music notation into a PDF.
Future<ReadUnit> _read(
  ImportUnit unit,
  List<Uint8List> bytes,
  String fingerprint, {
  required bool pdfTitles,
}) async {
  switch (unit.kind) {
    case ImportKind.pdf:
      final b = bytes.single;
      if (!_looksLikePdf(b)) {
        throw const ImportFailure(ImportProblem.unreadable);
      }
      return ReadUnit(
        pdf: b,
        fingerprint: fingerprint,
        title: pdfTitles ? await _titleIn(b) ?? '' : '',
        original: true,
      );
    case ImportKind.image:
      final pngs = [for (final b in bytes) ...await _readableImages(b)];
      return ReadUnit(pdf: await imagesToPdf(pngs), fingerprint: fingerprint);
    case ImportKind.text || ImportKind.chordPro:
      final text = decodeTextFile(bytes.single);
      final sheet = parseSongSheet(
        text,
        chords: unit.kind == ImportKind.chordPro,
      );
      return ReadUnit(
        pdf: await _songSheetPdf(sheet, stemOf(unit.name)),
        fingerprint: fingerprint,
        title: sheet.title,
        composer: sheet.composer,
      );
    case ImportKind.word:
      final b = bytes.single;
      final DocxDocument doc;
      try {
        doc = await Isolate.run(() => parseDocx(b));
      } on DocxFormatException {
        throw const ImportFailure(ImportProblem.unreadable);
      }
      if (!_hasContent(doc.blocks)) {
        throw const ImportFailure(ImportProblem.empty);
      }
      return ReadUnit(
        pdf: await _docxPdf(await withDrawnText(doc), await DocxFonts.load()),
        fingerprint: fingerprint,
        title: doc.title,
      );
    case ImportKind.audio:
      throw const ImportFailure(ImportProblem.audio);
    case ImportKind.package || ImportKind.unsupported || ImportKind.notation:
      throw const ImportFailure(ImportProblem.unsupported);
  }
}

/// [pdfTitle], which looks all through the file: off the UI thread for a big
/// one.
Future<String?> _titleIn(Uint8List pdf) async =>
    pdf.length < 256 * 1024 ? pdfTitle(pdf) : Isolate.run(() => pdfTitle(pdf));

/// Some text or a picture somewhere in [blocks].
bool _hasContent(List<DocBlock> blocks) => blocks.any(
  (b) => switch (b) {
    DocParagraph() => !b.isEmpty,
    DocTable(:final rows) => rows.any(
      (r) => r.any((c) => _hasContent(c.blocks)),
    ),
    DocPageBreak() => false,
  },
);

/// A PDF starts with "%PDF" (some writers put a little junk before it).
bool _looksLikePdf(Uint8List b) {
  final head = latin1.decode(b.sublist(0, b.length.clamp(0, 1024)));
  return head.contains('%PDF');
}

/// [bytes] as JPEG or PNG: those as they are, other images (TIFF, GIF,
/// BMP, WebP) decoded and saved as PNG, off the UI thread. A TIFF gives
/// one for each of its pages.
Future<List<Uint8List>> _readableImages(Uint8List bytes) async {
  final isJpeg = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
  final isPng = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
  if (isJpeg || isPng) return [bytes];
  final pngs = await Isolate.run(() {
    Uint8List? png(img.Image? image) =>
        image == null ? null : img.encodePng(image, singleFrame: true);
    if (img.findDecoderForData(bytes) case final img.TiffDecoder tiff) {
      final info = tiff.startDecode(bytes);
      if (info == null) return const <Uint8List>[];
      return [
        for (final page in tiffPages(info))
          ?png(tiff.decodeFrame(info.images.indexOf(page))),
      ];
    }
    return [?png(img.decodeImage(bytes))];
  });
  if (pngs.isEmpty) throw const ImportFailure(ImportProblem.unreadable);
  return pngs;
}

/// The pages of a TIFF, without the small copies (thumbnails) some files
/// keep of them.
List<img.TiffImage> tiffPages(img.TiffInfo info) {
  const subfileType = 254;
  return [
    for (final i in info.images)
      if ((i.tags[subfileType]?.read()?.toInt() ?? 0) & 1 == 0) i,
  ];
}

/// What an import learns by opening a PDF.
class PdfFacts {
  const PdfFacts({
    required this.pages,
    this.outline = const [],
    this.crops = const {},
  });

  final int pages;

  /// The table of contents (0-based pages), when asked for.
  final List<({String title, int page})> outline;

  /// Each page's printed area (page fractions), when asked for.
  final Map<int, Rect> crops;
}

/// Opens [pdf] and counts its pages; with [outline] reads its table of
/// contents, and with [crops] finds each page's printed area (stopping
/// early once [cancelled] says so). Throws [ImportFailure] for a
/// password-protected or broken PDF.
Future<PdfFacts> inspectPdf(
  Uint8List pdf, {
  bool outline = false,
  bool crops = false,
  bool Function()? cancelled,
}) async {
  final PdfDocument doc;
  try {
    doc = await PdfDocument.openData(pdf);
  } on PdfPasswordException {
    throw const ImportFailure(ImportProblem.passwordProtected);
  } on Object {
    throw const ImportFailure(ImportProblem.unreadable);
  }
  try {
    final pages = doc.pages.length;
    if (pages == 0) throw const ImportFailure(ImportProblem.unreadable);
    final entries = <({String title, int page})>[];
    if (outline) {
      void walk(List<PdfOutlineNode> nodes) {
        for (final n in nodes) {
          if (n.dest case final d?) {
            entries.add((title: n.title, page: d.pageNumber - 1));
          }
          walk(n.children);
        }
      }

      try {
        walk(await doc.loadOutline());
      } on Object {
        // No usable outline: import without bookmarks.
      }
    }
    final found = <int, Rect>{};
    if (crops) {
      for (final (p, page) in doc.pages.indexed) {
        if (cancelled?.call() ?? false) break;
        final r = await contentBounds(page);
        if (r != const Rect.fromLTRB(0, 0, 1, 1)) found[p] = r;
      }
    }
    return PdfFacts(pages: pages, outline: entries, crops: found);
  } finally {
    await doc.dispose();
  }
}

/// [songSheetPdf], made in a background isolate.
Future<Uint8List> _songSheetPdf(SongSheet sheet, String fallbackTitle) async {
  final text = await SheetText.of(sheet, fallbackTitle: fallbackTitle);
  return _offMain(
    () => songSheetPdf(sheet, text, fallbackTitle: fallbackTitle),
  );
}

/// [docxPdf], made in a background isolate.
Future<Uint8List> _docxPdf(DocxDocument doc, DocxFonts fonts) =>
    _offMain(() => docxPdf(doc, fonts));

/// [make] run in a background isolate; here when what it needs can't be
/// sent there.
Future<Uint8List> _offMain(Future<Uint8List> Function() make) async {
  try {
    return await Isolate.run(make);
  } on ArgumentError {
    return make();
  }
}
