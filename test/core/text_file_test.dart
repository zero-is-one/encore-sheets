import 'dart:convert';

import 'package:encore_sheets/core/text_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads UTF-8, with or without a byte order mark', () {
    expect(decodeTextFile(utf8.encode('Café')), 'Café');
    expect(decodeTextFile([0xEF, 0xBB, 0xBF, ...utf8.encode('Café')]), 'Café');
    expect(decodeTextFile(const []), '');
  });

  test('reads Windows-1252 and Latin-1', () {
    expect(decodeTextFile(latin1.encode('Café')), 'Café');
    // Curly quotes and a dash, as a Windows editor saves them.
    expect(decodeTextFile([0x93, 0x4F, 0x6C, 0xE9, 0x94, 0x96]), '“Olé”–');
  });

  test('keeps the rest of a UTF-8 file with a damaged character', () {
    expect(
      decodeTextFile([...utf8.encode('Dvořák, Fauré '), 0xE9]),
      'Dvořák, Fauré \uFFFD',
    );
  });

  test('reads UTF-16 of either byte order', () {
    final units = 'Café\t𝄞'.codeUnits;
    expect(
      decodeTextFile([
        0xFF, 0xFE, //
        for (final u in units) ...[u & 0xFF, u >> 8],
      ]),
      'Café\t𝄞',
    );
    expect(
      decodeTextFile([
        0xFE, 0xFF, //
        for (final u in units) ...[u >> 8, u & 0xFF],
      ]),
      'Café\t𝄞',
    );
  });
}
