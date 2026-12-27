import 'dart:ffi';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdfium_dart/pdfium_dart.dart';
import 'package:pdfrx/pdfrx.dart';

/// [pdf] for printing on [paper]: each page alone on a sheet of that size,
/// as large as fits and in the middle, turned when it's wide and the paper
/// tall or the other way round. Printers draw a page at its own size from a
/// corner, and lose what's past the paper.
///
/// It's [pdf] as it was when the paper has no real size, or it can't be
/// done.
Future<Uint8List> fitToPaper(Uint8List pdf, pw_pdf.PdfPageFormat paper) async {
  final (w, h) = (paper.width, paper.height);
  // Android's "unknown" paper is a line; the longest a PDF page may be is
  // 14400.
  if (!(math.min(w, h) >= 36 && math.max(w, h) <= 14400)) return pdf;
  try {
    await PdfrxEntryFunctions.instance.init();
    final out = await PdfrxEntryFunctions.instance.compute(_fit, (
      pdf: pdf,
      width: w,
      height: h,
      module: Pdfrx.pdfiumModulePath,
    ));
    return out ?? pdf;
  } on Object catch (e) {
    debugPrint('Fitting to the paper: $e');
    return pdf;
  }
}

/// [fitToPaper] on pdfrx's own thread: PDFium may only be used from one.
Uint8List? _fit(
  ({Uint8List pdf, double width, double height, String? module}) m,
) => using((arena) {
  final pdfium = getPdfium(modulePath: m.module);
  final data = arena<Uint8>(m.pdf.length);
  data.asTypedList(m.pdf.length).setAll(0, m.pdf);
  final doc = pdfium.FPDF_LoadMemDocument(data.cast(), m.pdf.length, nullptr);
  if (doc == nullptr) return null;
  final sheets = pdfium.FPDF_CreateNewDocument();
  try {
    final count = pdfium.FPDF_GetPageCount(doc);
    for (var i = 0; i < count; i++) {
      _addSheet(pdfium, sheets, doc, i, m.width, m.height);
    }
    return _save(pdfium, sheets, arena);
  } finally {
    pdfium.FPDF_CloseDocument(sheets);
    pdfium.FPDF_CloseDocument(doc);
  }
});

/// Adds a sheet of [w] × [h] to [sheets], with page [i] of [doc] on it.
void _addSheet(
  PDFium pdfium,
  FPDF_DOCUMENT sheets,
  FPDF_DOCUMENT doc,
  int i,
  double w,
  double h,
) {
  final page = pdfium.FPDF_LoadPage(doc, i);
  if (page == nullptr) throw StateError('Page ${i + 1} is damaged');
  // As it reads: turned, and cut to what shows.
  final pw = pdfium.FPDF_GetPageWidthF(page);
  final ph = pdfium.FPDF_GetPageHeightF(page);
  // Highlights and typed notes are drawn over a page, not part of it, and
  // only the page itself goes on the sheet.
  pdfium.FPDFPage_Flatten(page, FLAT_PRINT);
  pdfium.FPDF_ClosePage(page);
  final form = pdfium.FPDF_NewXObjectFromPage(sheets, doc, i);
  if (form == nullptr) throw StateError('Page ${i + 1} is damaged');
  final drawing = pdfium.FPDF_NewFormObjectFromXObject(form);
  pdfium.FPDF_CloseXObject(form);

  final sheet = pdfium.FPDFPage_New(sheets, i, w, h);
  if (pw > ph && w < h || pw < ph && w > h) {
    // A quarter turn clockwise.
    final scale = math.min(w / ph, h / pw);
    pdfium.FPDFPageObj_Transform(
      drawing,
      0,
      -scale,
      scale,
      0,
      (w - ph * scale) / 2,
      (h + pw * scale) / 2,
    );
  } else {
    final scale = math.min(w / pw, h / ph);
    pdfium.FPDFPageObj_Transform(
      drawing,
      scale,
      0,
      0,
      scale,
      (w - pw * scale) / 2,
      (h - ph * scale) / 2,
    );
  }
  pdfium.FPDFPage_InsertObject(sheet, drawing);
  pdfium.FPDFPage_GenerateContent(sheet);
  pdfium.FPDF_ClosePage(sheet);
}

Uint8List? _save(PDFium pdfium, FPDF_DOCUMENT doc, Arena arena) {
  final out = BytesBuilder();
  final write =
      NativeCallable<
        Int Function(Pointer<FPDF_FILEWRITE>, Pointer<Void>, UnsignedLong)
      >.isolateLocal((Pointer<FPDF_FILEWRITE> _, Pointer<Void> data, int size) {
        out.add(data.cast<Uint8>().asTypedList(size));
        return 1;
      }, exceptionalReturn: 0);
  try {
    final file = arena<FPDF_FILEWRITE>();
    file.ref
      ..version = 1
      ..WriteBlock = write.nativeFunction;
    final saved = pdfium.FPDF_SaveAsCopy(doc, file, FPDF_NO_INCREMENTAL);
    return saved == 0 ? null : out.toBytes();
  } finally {
    write.close();
  }
}
