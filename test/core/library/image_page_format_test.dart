import 'package:encore_sheets/core/library/library_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

void main() {
  test('an image makes a page of its own shape, A4-long', () {
    final portrait = imagePageFormat(1000, 2000);
    expect(portrait.height, closeTo(PdfPageFormat.a4.height, 1e-9));
    expect(portrait.width / portrait.height, closeTo(0.5, 1e-9));

    final landscape = imagePageFormat(3000, 2000);
    expect(landscape.width, closeTo(PdfPageFormat.a4.height, 1e-9));
    expect(landscape.width / landscape.height, closeTo(1.5, 1e-9));
  });

  test('an image of unknown size gets A4', () {
    expect(imagePageFormat(null, 10), PdfPageFormat.a4);
    expect(imagePageFormat(0, 10), PdfPageFormat.a4);
  });
}
