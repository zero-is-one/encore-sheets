import 'dart:typed_data';

import 'package:encore_sheets/core/widgets/score_cover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A PNG's signature and IHDR chunk header: enough for [pngSize].
Uint8List _png(int w, int h) {
  final b = ByteData(24);
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  for (final (i, v) in signature.indexed) {
    b.setUint8(i, v);
  }
  b
    ..setUint32(8, 13)
    ..setUint32(12, 0x49484452) // IHDR
    ..setUint32(16, w)
    ..setUint32(20, h);
  return b.buffer.asUint8List();
}

void main() {
  test('reads a PNG\'s size from its header', () {
    expect(pngSize(_png(240, 311)), const Size(240, 311));
  });

  test('null for anything that isn\'t a PNG', () {
    expect(pngSize(Uint8List(10)), isNull);
    expect(pngSize(Uint8List(24)), isNull);
    expect(pngSize(_png(0, 311)), isNull);
  });
}
