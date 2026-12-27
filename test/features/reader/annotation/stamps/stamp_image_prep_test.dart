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
  test('a damaged picture is no picture, whatever its format', () {
    final im = img.Image(width: 60, height: 60);
    for (final whole in [img.encodeGif(im), img.encodeBmp(im)]) {
      final cut = Uint8List.fromList(whole.sublist(0, whole.length ~/ 2));
      expect(prepareStampImageNow(cut, inkOnly: false), isNull);
    }
  });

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

  test('a quarter turn stands it up; more paper removal takes gray paper', () {
    final turned = prepareStampImageNow(
      _picture(100, 100, 20, 40, 40, 20),
      inkOnly: true,
      turns: 1,
    )!;
    expect(turned.aspect, closeTo(0.5, 1e-9));

    // A gray sheet with a black box: kept at the start, gone at full.
    final im = img.Image(width: 20, height: 20)
      ..clear(img.ColorRgb8(190, 190, 190));
    img.fillRect(im, x1: 5, y1: 5, x2: 9, y2: 9, color: img.ColorRgb8(0, 0, 0));
    final bytes = Uint8List.fromList(img.encodePng(im));
    final some = prepareStampImageNow(bytes, inkOnly: true)!;
    expect(img.decodePng(some.png)!.width, 20);
    final all = prepareStampImageNow(bytes, inkOnly: true, paper: 1)!;
    expect(img.decodePng(all.png)!.width, 5);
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

  testWidgets('a picture only the system reads is converted', (tester) async {
    // A WBMP, 32 by 16, standing in for HEIC on a Mac: black, but for its
    // upper half.
    final photo = Uint8List.fromList([
      ...[0, 0, 32, 16],
      ...List.filled(32, 255),
      ...List.filled(32, 0),
    ]);
    expect(prepareStampImageNow(photo, inkOnly: true), isNull);
    final made = await tester.runAsync(
      () => prepareStampImage(photo, inkOnly: true),
    );
    final png = img.decodePng(made!.png)!;
    expect(png.width, 32);
    expect(png.height, closeTo(8, 1));
  });
}
