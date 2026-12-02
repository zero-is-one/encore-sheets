import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("a blank page is the PDF's white in the paper's tone", () {
    expect(Paper.white.blank, const Color(0xFFFDFCF8));
    expect(Paper.night.blank, const Color(0xFF101012));
  });

  test('each tone keeps one matrix, so drawn pages share it', () {
    for (final p in Paper.values) {
      expect(identical(p.matrix, p.matrix), isTrue);
    }
  });
}
