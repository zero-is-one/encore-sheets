import 'dart:typed_data';

import 'package:encore_sheets/features/reader/practice/audio/wave_shapes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// A file of the audiowaveform format, with [samples] lowest then highest.
  Uint8List file(List<int> samples, {required bool eight}) {
    final size = eight ? 1 : 2;
    final data = ByteData(20 + samples.length * size)
      ..setUint32(0, 1, Endian.little)
      ..setUint32(4, eight ? 1 : 0, Endian.little);
    for (final (i, s) in samples.indexed) {
      eight
          ? data.setInt8(20 + i, s)
          : data.setInt16(20 + i * 2, s, Endian.little);
    }
    return data.buffer.asUint8List();
  }

  test('reads how loud each stretch is, in 16 and in 8 bits', () {
    expect(WaveShapes.peaksOf(file([-300, 200, -5, 1000], eight: false)), [
      300,
      1000,
    ]);
    expect(WaveShapes.peaksOf(file([-30, 20, -5, 100], eight: true)), [
      30,
      100,
    ]);
    expect(WaveShapes.peaksOf(Uint8List(4)), isEmpty);
  });

  test('scales to the loudest', () {
    expect(WaveShapes.scaled([0, 500, 1000]), [0, 128, 255]);
    expect(WaveShapes.scaled([0, 0]), [0, 0]);
  });
}
