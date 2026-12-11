import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library_import.dart';
import '../../reader/marks/page_analysis.dart';
import 'abc.dart';
import 'chordpro.dart';
import 'import_fingerprints.dart';
import 'import_report.dart';
import 'import_units.dart';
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

/// Reads [unit]'s files into PDFs: one, or for an ABC file one per tune.
/// [pdfTitles]: take a PDF's own title. Throws [ImportFailure] for files
/// that can't make a score.
Future<List<ReadUnit>> readUnits(
  ImportUnit unit, {
  bool pdfTitles = false,
}) async {
  final bytes = [for (final f in unit.files) await f.readAsBytes()];
  if (bytes.any((b) => b.isEmpty)) {
    throw const ImportFailure(ImportProblem.empty);
  }
  final fingerprint = ImportFingerprints.of(bytes);
  if (unit.kind != ImportKind.abc) {
    return [await _read(unit, bytes, fingerprint, pdfTitles: pdfTitles)];
  }
  final List<AbcTune> tunes;
  try {
    tunes = await engraveAbc(utf8.decode(bytes.single, allowMalformed: true));
  } on FormatException {
    throw const ImportFailure(ImportProblem.unreadable);
  }
  return [
    for (final t in tunes)
      ReadUnit(
        pdf: t.pdf,
        // Per tune in a book, so a tune imported before (alone or from
        // another book) is found as a duplicate.
        fingerprint: tunes.length == 1
            ? fingerprint
            : ImportFingerprints.of([utf8.encode(t.text)]),
        title: t.title,
        composer: t.composer,
      ),
  ];
}

/// Reads one unit that isn't ABC into a PDF.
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
        title: pdfTitles ? pdfTitle(b) ?? '' : '',
        original: true,
      );
    case ImportKind.image:
      final pngs = [for (final b in bytes) await _readableImage(b)];
      return ReadUnit(pdf: await imagesToPdf(pngs), fingerprint: fingerprint);
    case ImportKind.text || ImportKind.chordPro:
      final text = utf8.decode(bytes.single, allowMalformed: true);
      final sheet = parseSongSheet(
        text,
        chords: unit.kind == ImportKind.chordPro,
      );
      return ReadUnit(
        pdf: await songSheetPdf(sheet, fallbackTitle: stemOf(unit.name)),
        fingerprint: fingerprint,
        title: sheet.title,
        composer: sheet.composer,
      );
    case ImportKind.audio:
      throw const ImportFailure(ImportProblem.audio);
    case ImportKind.package || ImportKind.unsupported || ImportKind.abc:
      throw const ImportFailure(ImportProblem.unsupported);
  }
}

/// A PDF starts with "%PDF" (some writers put a little junk before it).
bool _looksLikePdf(Uint8List b) {
  final head = latin1.decode(b.sublist(0, b.length.clamp(0, 1024)));
  return head.contains('%PDF');
}

/// [bytes] as JPEG or PNG: those as they are, other images (TIFF, GIF,
/// BMP, WebP) decoded and saved as PNG, off the UI thread.
Future<Uint8List> _readableImage(Uint8List bytes) async {
  final isJpeg = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
  final isPng = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
  if (isJpeg || isPng) return bytes;
  final png = await Isolate.run(() {
    final image = img.decodeImage(bytes);
    return image == null ? null : img.encodePng(image);
  });
  if (png == null) throw const ImportFailure(ImportProblem.unreadable);
  return png;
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
