import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

import '../known_problem.dart';
import '../models/score.dart';
import '../models/score_section.dart';
import '../storage/app_storage.dart';
import '../storage/replace_file.dart';
import 'file_hash.dart';
import 'library.dart';
import 'page_ids.dart';
import 'pdf_sources.dart';

/// The library was replaced (a restore) while a PDF was on its way into it.
class LibraryGone implements KnownProblem {
  const LibraryGone();
}

/// Adding scores to the library from files.
extension LibraryImport on Library {
  void _checkInUse() {
    if (isReplaced) throw const LibraryGone();
  }

  /// Copies the PDF [bytes] into the library as a new score named after
  /// [fileName] ("Clair de lune - Debussy.pdf" → title and composer), or
  /// [title] and [composer] when given. [pages] saves counting them again;
  /// [tags] and [libraries] go on the score as they are, and [source] is
  /// where the PDF came from. Returns the new score as the library keeps
  /// it (with its uid).
  Future<Score> importPdf(
    Uint8List bytes, {
    required String fileName,
    String? title,
    String? composer,
    int? pages,
    List<String> tags = const [],
    List<String> libraries = const [],
    PdfSource? source,
  }) async {
    pages ??= await _countPages(bytes);
    _checkInUse();
    final id = reserveScoreId();
    final file = 'scores/$id.pdf';
    if (AppStorage.persistent) {
      // Nothing stays behind when it doesn't fit.
      await replaceFile(AppStorage.file(file), bytes);
      _checkInUse();
    }
    final named = scoreNameFromFile(fileName);
    final score = Score(
      id: id,
      title: title ?? named.title,
      composer: composer ?? named.composer,
      pages: pages,
      tags: tags,
      libraries: libraries,
      addedAt: DateTime.now(),
      file: AppStorage.persistent ? file : null,
    );
    add(score);
    final added = byId(id);
    if (source != null) PdfSources.shared.added(added.uid, source);
    return added;
  }

  /// Imports a PDF file from disk.
  Future<Score> importPdfFile(File f) => f.readAsBytes().then(
    (b) => importPdf(b, fileName: f.uri.pathSegments.last),
  );

  /// Turns photos or images ([images], encoded PNG or JPEG) into a PDF, one
  /// page each, and imports it as [title].
  Future<Score> importImages(
    List<Uint8List> images, {
    required String title,
    PdfSource? source,
  }) async => importPdf(
    await imagesToPdf(images),
    fileName: '$title.pdf',
    title: title,
    // Else guessed from a title like "Suite 1 - Gigue".
    composer: '',
    source: source,
  );

  /// Rewrites score [s]'s PDF with [bytes] (page edits), updating its page
  /// count. Open views reload it. The pages keep their ids ([PageIds]):
  /// [order] has, for each new page, the old one it was, or [pageIds] gives
  /// them. With neither, they're another PDF's.
  Future<Score> replacePdf(
    Score s,
    Uint8List bytes, {
    void Function()? check,
    List<int?>? order,
    List<String>? pageIds,
  }) async {
    final pages = await _countPages(bytes);
    final before = order == null ? null : await PageIds.now(s);
    _checkInUse();
    check?.call();
    var file = s.file;
    if (AppStorage.persistent) {
      if (file == null || file.startsWith('asset:')) {
        file = 'scores/${s.id}.pdf';
      }
      await replaceFile(AppStorage.file(file), bytes);
      _checkInUse();
      PageIds.save(
        s.id,
        before == null || order!.length != pages
            ? pageIds
            : PageIds.moved(before, order, PageIds.of(hashBytes(bytes), pages)),
      );
    }
    // As it is by now: it may have been edited while the file was written.
    final updated = (liveScore(s.id) ?? s)
        .copyWith(pages: pages, file: file)
        .stamped([ScoreSection.document], DateTime.now());
    Library.bumpRevision(s.id);
    update(updated);
    return updated;
  }

  static Future<int> _countPages(Uint8List bytes) async {
    try {
      final doc = await PdfDocument.openData(bytes);
      final n = doc.pages.length;
      await doc.dispose();
      return n;
    } on Object {
      return 1;
    }
  }
}

/// Title and composer guessed from a file name: "Title - Composer.pdf",
/// with underscores read as spaces.
({String title, String composer}) scoreNameFromFile(String fileName) {
  var base = fileName.replaceAll(RegExp(r'\.[A-Za-z0-9]+$'), '');
  base = base.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final parts = base.split(' - ');
  if (parts.length >= 2) {
    return (
      title: parts.first.trim(),
      composer: parts.sublist(1).join(' - ').trim(),
    );
  }
  return (title: base.isEmpty ? 'Untitled' : base, composer: '');
}

/// A PDF with each of [images] on a page of its own shape (a landscape
/// photo makes a landscape page), its longer side as long as A4's. Made
/// in a background isolate.
Future<Uint8List> imagesToPdf(List<Uint8List> images) =>
    Isolate.run(() => _imagesToPdf(images));

Future<Uint8List> _imagesToPdf(List<Uint8List> images) {
  final doc = pw.Document();
  for (final bytes in images) {
    final image = pw.MemoryImage(bytes);
    doc.addPage(
      pw.Page(
        pageFormat: imagePageFormat(image.width, image.height),
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
  }
  return doc.save();
}

/// A page the shape of a [width] by [height] image (turned upright), its
/// longer side A4's height; A4 when the size is unknown.
pw_pdf.PdfPageFormat imagePageFormat(int? width, int? height) {
  const a4 = pw_pdf.PdfPageFormat.a4;
  if (width == null || height == null || width <= 0 || height <= 0) return a4;
  final scale = a4.height / (width > height ? width : height);
  return pw_pdf.PdfPageFormat(width * scale, height * scale);
}
