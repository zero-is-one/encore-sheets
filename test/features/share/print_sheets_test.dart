import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/features/share/print_sheets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart' show PdfColors, PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

const _paper = PdfPageFormat(612, 792);

/// A page of [w] × [h], black all over but for a red corner at its top
/// left, turned clockwise by [turns] quarters as a scanner does it.
Future<Uint8List> _page(double w, double h, {int turns = 0}) async {
  final doc = pw.Document()
    ..addPage(
      pw.Page(
        pageFormat: PdfPageFormat(w, h),
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Container(
          color: PdfColors.black,
          alignment: pw.Alignment.topLeft,
          child: pw.Container(
            width: w / 5,
            height: h / 5,
            color: PdfColors.red,
          ),
        ),
      ),
    );
  final bytes = await doc.save();
  if (turns == 0) return bytes;
  final pdf = await PdfDocument.openData(bytes);
  pdf.pages = [pdf.pages.single.rotatedBy(PdfPageRotation.values[turns])];
  final out = await pdf.encodePdf();
  await pdf.dispose();
  return out;
}

/// The only page of [pdf]: its size, the box the drawing takes and where
/// the red is in it, in quarters (left or right, top or bottom).
Future<({Size size, Rect box, Alignment? red})> _look(Uint8List pdf) async {
  final doc = await PdfDocument.openData(pdf);
  final page = doc.pages.single;
  final w = page.width.round(), h = page.height.round();
  final img = (await page.render(
    fullWidth: page.width,
    fullHeight: page.height,
    backgroundColor: 0xFFFFFFFF,
  ))!;
  Rect? box, red;
  for (var y = 0; y < img.height; y++) {
    for (var x = 0; x < img.width; x++) {
      final i = (y * img.width + x) * 4;
      final (b, r) = (img.pixels[i], img.pixels[i + 2]);
      if (b > 100) continue;
      final at = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
      box = box?.expandToInclude(at) ?? at;
      if (r > 150) red = red?.expandToInclude(at) ?? at;
    }
  }
  img.dispose();
  await doc.dispose();
  return (
    size: Size(w.toDouble(), h.toDouble()),
    box: box!,
    red: red == null
        ? null
        : Alignment(
            red.center.dx < box.center.dx ? -1 : 1,
            red.center.dy < box.center.dy ? -1 : 1,
          ),
  );
}

Matcher _near(double v) => moreOrLessEquals(v, epsilon: 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => pdfrxInitialize());

  test('an A4 page is whole on Letter, in the middle', () async {
    final a4 = await _page(595, 842);
    final (:size, :box, :red) = await _look(await fitToPaper(a4, _paper));
    expect(size, const Size(612, 792));
    expect(box.height, _near(792));
    expect(box.width, _near(595 * 792 / 842));
    expect(box.center.dx, _near(306));
    expect(red, Alignment.topLeft);
  });

  test('a page of the paper\'s size stays as it is', () async {
    final page = await _page(612, 792);
    final (:size, :box, red: _) = await _look(await fitToPaper(page, _paper));
    expect(size, const Size(612, 792));
    expect(box.width, _near(612));
    expect(box.height, _near(792));
  });

  test('a scan with a point for every pixel fits', () async {
    final scan = await _page(2550, 3300);
    final (:size, :box, red: _) = await _look(await fitToPaper(scan, _paper));
    expect(size, const Size(612, 792));
    expect(box.width, _near(612));
    expect(box.height, _near(792));
  });

  test('a wide page is turned to fill the paper', () async {
    final wide = await _page(792, 612);
    final (:size, :box, :red) = await _look(await fitToPaper(wide, _paper));
    expect(size, const Size(612, 792));
    expect(box.width, _near(612));
    expect(box.height, _near(792));
    expect(red, Alignment.topRight);
    // On wide paper it stays upright.
    final along = await _look(await fitToPaper(wide, _paper.landscape));
    expect(along.size, const Size(792, 612));
    expect(along.red, Alignment.topLeft);
  });

  test('a page stored turned prints as it reads', () async {
    // Reads as 595 × 842, its red corner turned to the top right.
    final page = await _page(842, 595, turns: 1);
    final (:size, :box, :red) = await _look(await fitToPaper(page, _paper));
    expect(size, const Size(612, 792));
    expect(box.height, _near(792));
    expect(box.width, _near(595 * 792 / 842));
    expect(red, Alignment.topRight);
  });

  test('only what shows of a cut page is printed, all of it', () async {
    // Black all over, showing 400 × 600 of it from (100, 50) on.
    const draw = '0 0 1000 1000 re f';
    final cut = utf8.encode(
      '%PDF-1.4\n'
      '1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
      '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
      '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 1000 1000]'
      '/CropBox[100 50 500 650]/Resources<<>>/Contents 4 0 R>>endobj\n'
      '4 0 obj<</Length ${draw.length}>>stream\n$draw\nendstream endobj\n'
      'trailer<</Root 1 0 R>>\n%%EOF\n',
    );
    final (:size, :box, red: _) = await _look(await fitToPaper(cut, _paper));
    expect(size, const Size(612, 792));
    expect(box.height, _near(792));
    expect(box.width, _near(528));
    expect(box.center.dx, _near(306));
  });

  test('every page of several comes, in order', () async {
    final doc = pw.Document();
    for (final w in [300.0, 150.0]) {
      doc.addPage(
        pw.Page(pageFormat: PdfPageFormat(w, 400), build: (_) => pw.SizedBox()),
      );
    }
    final out = await PdfDocument.openData(
      await fitToPaper(await doc.save(), _paper),
    );
    addTearDown(out.dispose);
    expect(
      [for (final p in out.pages) (p.width, p.height)],
      [(612, 792), (612, 792)],
    );
  });

  test('paper of no real size changes nothing', () async {
    final page = await _page(595, 842);
    const line = PdfPageFormat(0.072, 100000);
    expect(await fitToPaper(page, line), same(page));
  });
}
