import 'dart:typed_data';

import 'package:encore_sheets/features/reader/annotation/stamps/stamp_image_prep.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// A white picture [w] × [h] with a black box from (x, y), bw × bh.
Uint8List _picture(int w, int h, int x, int y, int bw, int bh) {
  final im = img.Image(width: w, height: h)
    ..clear(img.ColorRgb8(255, 255, 255));
  img.fillRect(
    im,
    x1: x,
    y1: y,
    x2: x + bw - 1,
    y2: y + bh - 1,
    color: img.ColorRgb8(0, 0, 0),
  );
  return Uint8List.fromList(img.encodePng(im));
}

void main() {
  test('ink only keeps the dark marks, trimmed, and drops the paper', () {
    final made = prepareStampImageNow(
      _picture(100, 100, 20, 40, 40, 20),
      inkOnly: true,
    )!;
    expect(made.aspect, closeTo(2, 1e-9));
    final out = img.decodePng(made.png)!;
    expect(out.width, 40);
    expect(out.getPixel(0, 0).a, 255);
  });

  test('keeping colours removes only white paper', () {
    final im = img.Image(width: 10, height: 10)
      ..clear(img.ColorRgb8(255, 255, 255));
    im.setPixel(5, 5, img.ColorRgb8(200, 0, 0));
    final made = prepareStampImageNow(
      Uint8List.fromList(img.encodePng(im)),
      inkOnly: false,
    )!;
    final out = img.decodePng(made.png)!;
    expect(out.width, 1);
    expect(out.getPixel(0, 0).r, 200);
  });

  test('big pictures shrink; blank or broken ones give nothing', () {
    final big = prepareStampImageNow(
      _picture(2000, 1000, 0, 0, 2000, 1000),
      inkOnly: true,
    )!;
    expect(img.decodePng(big.png)!.width, stampImageMax);
    expect(
      prepareStampImageNow(
        Uint8List.fromList(
          img.encodePng(
            img.Image(width: 20, height: 20)
              ..clear(img.ColorRgb8(255, 255, 255)),
          ),
        ),
        inkOnly: true,
      ),
      isNull,
    );
    expect(
      prepareStampImageNow(Uint8List.fromList([1, 2, 3]), inkOnly: true),
      isNull,
    );
  });
}
