import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('White shows the page untouched', () {
    expect(Paper.white.matrix, isNull);
    expect(Paper.white.filter, isNull);
    expect(Paper.white.blank, const Color(0xFFFFFFFF));
  });

  test("a blank page is the PDF's white in the paper's tone", () {
    expect(Paper.sepia.blank, const Color(0xFFF2E6CC));
    expect(Paper.night.blank, const Color(0xFF101012));
  });

  test('each tone keeps one matrix, so drawn pages share it', () {
    for (final p in Paper.values) {
      expect(identical(p.matrix, p.matrix), isTrue);
    }
  });
}
