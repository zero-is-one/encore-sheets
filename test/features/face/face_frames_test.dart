import 'dart:typed_data';

import 'package:encore_sheets/features/face/face_frames.dart';
import 'package:flutter_test/flutter_test.dart';

/// The red channel of each pixel of [f], row by row.
List<int> _reds(RgbFrame f) => [
  for (var i = 0; i < f.width * f.height; i++) f.rgb[i * 3],
];

void main() {
  group('bgraToRgb', () {
    // A 2×1 image: blue-ish pixel A (red 10), then B (red 20).
    final bgra = Uint8List.fromList([1, 2, 10, 255, 3, 4, 20, 255]);

    test('swaps the channels', () {
      final f = bgraToRgb(bgra, width: 2, height: 1, stride: 8);
      expect(f.rgb, [10, 2, 1, 20, 4, 3]);
    });

    test('turns the image clockwise', () {
      final once = bgraToRgb(bgra, width: 2, height: 1, stride: 8, turns: 1);
      expect((once.width, once.height), (1, 2));
      // A, then B under it.
      expect(_reds(once), [10, 20]);
      final half = bgraToRgb(bgra, width: 2, height: 1, stride: 8, turns: 2);
      expect(_reds(half), [20, 10]);
      final thrice = bgraToRgb(bgra, width: 2, height: 1, stride: 8, turns: 3);
      expect(_reds(thrice), [20, 10]);
    });

    test('skips row padding', () {
      final padded = Uint8List.fromList([
        1, 2, 10, 255, 0, 0, 0, 0, //
        1, 2, 30, 255, 0, 0, 0, 0,
      ]);
      final f = bgraToRgb(padded, width: 1, height: 2, stride: 8);
      expect(_reds(f), [10, 30]);
    });
  });

  group('maxSide', () {
    // A 4×2 image whose pixels' red is 10…80, row by row.
    final bgra = Uint8List.fromList([
      for (var i = 1; i <= 8; i++) ...[0, 0, i * 10, 255],
    ]);

    test('takes every nth pixel, keeping the shape', () {
      final f = bgraToRgb(bgra, width: 4, height: 2, stride: 16, maxSide: 2);
      expect((f.width, f.height), (2, 1));
      expect(_reds(f), [10, 30]);
    });

    test('turned, shrinks the upright picture', () {
      final f = bgraToRgb(
        bgra,
        width: 4,
        height: 2,
        stride: 16,
        turns: 1,
        maxSide: 2,
      );
      expect((f.width, f.height), (1, 2));
      // Turned clockwise: the bottom-left pixel comes to the top-left.
      expect(_reds(f), [50, 70]);
    });

    test('leaves a small enough picture as it is', () {
      final f = bgraToRgb(bgra, width: 4, height: 2, stride: 16, maxSide: 4);
      expect(_reds(f), [10, 20, 30, 40, 50, 60, 70, 80]);
    });
  });

  test('nv21ToRgb shrinks like bgraToRgb', () {
    // 4×2 luma, neutral chroma for each 2×2 block.
    final nv21 = Uint8List.fromList([
      0, 50, 100, 150, //
      200, 210, 220, 230,
      128, 128, 128, 128,
    ]);
    final f = nv21ToRgb(nv21, width: 4, height: 2, stride: 4, maxSide: 2);
    expect((f.width, f.height), (2, 1));
    expect(_reds(f), [0, 100]);
  });

  test('nv21ToRgb turns grey luma into grey pixels', () {
    // 2×2: luma 0, 100, 200, 255; neutral chroma.
    final nv21 = Uint8List.fromList([0, 100, 200, 255, 128, 128]);
    final f = nv21ToRgb(nv21, width: 2, height: 2, stride: 2, turns: 1);
    expect((f.width, f.height), (2, 2));
    // Turned clockwise: the bottom-left pixel comes to the top-left.
    expect(_reds(f), [200, 0, 255, 100]);
    expect(f.rgb.sublist(0, 3), [200, 200, 200]);
  });
}
