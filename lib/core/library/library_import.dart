import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

import '../models/score.dart';
import '../storage/app_storage.dart';
import 'library.dart';

/// Adding scores to the library from files.
extension LibraryImport on Library {
  /// Copies the PDF [bytes] into the library as a new score named after
  /// [fileName] ("Clair de lune - Debussy.pdf" → title and composer), or
  /// [title] and [composer] when given. [pages] saves counting them again;
  /// [tags] and [libraries] go on the score as they are. Returns the new
  /// score as the library keeps it (with its uid).
  Future<Score> importPdf(
    Uint8List bytes, {
    required String fileName,
    String? title,
    String? composer,
    int? pages,
    List<String> tags = const [],
    List<String> libraries = const [],
  }) async {
    final id = nextScoreId;
    pages ??= await _countPages(bytes);
    final file = 'scores/$id.pdf';
    if (AppStorage.persistent) {
      final f = AppStorage.file(file);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes, flush: true);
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
    return byId(id);
  }

  /// Imports a PDF file from disk.
  Future<Score> importPdfFile(File f) => f.readAsBytes().then(
    (b) => importPdf(b, fileName: f.uri.pathSegments.last),
  );

  /// Turns photos or images ([images], encoded PNG or JPEG) into a PDF, one
  /// page each, and imports it as [title].
  Future<Score> importImages(List<Uint8List> images, {required String title}) =>
      imagesToPdf(images)
          .then((pdf) => importPdf(pdf, fileName: '$title.pdf', title: title));

  /// Rewrites score [s]'s PDF with [bytes] (page edits), updating its page
  /// count. Open views reload it.
  Future<Score> replacePdf(Score s, Uint8List bytes) async {
    final pages = await _countPages(bytes);
    var file = s.file;
    if (AppStorage.persistent) {
      if (file == null || file.startsWith('asset:')) {
        file = 'scores/${s.id}.pdf';
      }
      await AppStorage.file(file).writeAsBytes(bytes, flush: true);
    }
    final updated = s.copyWith(pages: pages, file: file);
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

/// A PDF with each of [images] fitted to its own A4 page.
Future<Uint8List> imagesToPdf(List<Uint8List> images) {
  final doc = pw.Document();
  for (final bytes in images) {
    final image = pw.MemoryImage(bytes);
    doc.addPage(
      pw.Page(
        pageFormat: pw_pdf.PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
  }
  return doc.save();
}
