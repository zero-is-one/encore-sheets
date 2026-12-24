import 'dart:math' as math;
import 'dart:typed_data';

import 'package:encore_sheets/features/import/scan/scan_models.dart';
import 'package:encore_sheets/features/import/scan/scan_processing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// The color a photo that is all [color] is saved in.
Future<List<int>> _saved(
  (int, int, int) color, {
  required double contrast,
  required bool bw,
}) async {
  final photo = img.Image(width: 240, height: 240);
  final (r, g, b) = color;
  img.fill(photo, color: img.ColorRgb8(r, g, b));
  final jpg = await processScan(img.encodePng(photo), (
    corners: const [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)],
    quarterTurns: 1,
    contrast: contrast,
    blackAndWhite: bw,
  ));
  final p = img.decodeJpg(jpg)!.getPixel(120, 120);
  return [p.r.toInt(), p.g.toInt(), p.b.toInt()];
}

void main() {
  test('a page lying askew keeps its proportions', () async {
    // 300 by 400 pixels, turned 20 degrees, in a 600 by 800 photo.
    final photo = img.Image(width: 600, height: 800);
    final (c, s) = (math.cos(math.pi / 9), math.sin(math.pi / 9));
    Offset at(double x, double y) =>
        Offset((300 + x * c - y * s) / 599, (400 + x * s + y * c) / 799);
    final page = img.decodeJpg(
      await processScan(img.encodePng(photo), (
        corners: [at(-150, -200), at(150, -200), at(150, 200), at(-150, 200)],
        quarterTurns: 0,
        contrast: 1,
        blackAndWhite: false,
      )),
    )!;
    expect(page.width, closeTo(300, 1));
    expect(page.height, closeTo(400, 1));
  });

  test('a photo is reviewed in its upright shape', () async {
    final wide = img.Image(width: 400, height: 300);
    expect((await findPage(img.encodeJpg(wide)))!.aspect, closeTo(4 / 3, 0.01));
    // Kept sideways, as a camera does, with a note to turn it.
    wide.exif.imageIfd.orientation = 6;
    expect((await findPage(img.encodeJpg(wide)))!.aspect, closeTo(3 / 4, 0.01));
  });

  test('a photo without a page in it is kept whole', () async {
    final white = img.Image(width: 300, height: 400);
    img.fill(white, color: img.ColorRgb8(255, 255, 255));
    expect((await findPage(img.encodeJpg(white)))!.corners, const [
      Offset.zero,
      Offset(1, 0),
      Offset(1, 1),
      Offset(0, 1),
    ]);
  });

  testWidgets('a photo only the system reads is converted', (tester) async {
    // A WBMP, 32 by 16, standing in for HEIC on a Mac.
    final photo = Uint8List.fromList([
      ...[0, 0, 32, 16],
      ...List.filled(64, 255),
    ]);
    expect(img.decodeImage(photo), isNull);
    final read = await tester.runAsync(() => readPhoto(photo));
    final (bytes, found) = read!;
    expect(found.aspect, 2);
    final picture = img.decodeImage(bytes)!;
    expect((picture.width, picture.height), (32, 16));
    expect(picture.getPixel(5, 5).g, greaterThan(250));
    // One the system can't read either.
    final none = Uint8List.fromList(List.filled(100, 7));
    expect(await tester.runAsync(() => readPhoto(none)), isNull);
  });

  test('gray paper turns white in black and white, as in the review', () async {
    expect(await _saved((179, 179, 179), contrast: 2, bw: true), [
      for (var i = 0; i < 3; i++) greaterThan(250),
    ]);
  });

  test('gray, one-bit and see-through pictures keep their look', () async {
    // White paper with a black block in the middle.
    img.Image picture(
      img.Format format,
      List<num> paper,
      List<num> ink, {
      bool palette = false,
    }) {
      final p = img.Image(
        width: 240,
        height: 240,
        format: format,
        numChannels: palette ? 3 : paper.length,
        withPalette: palette,
      );
      if (palette) p.palette!.setRgb(1, 255, 255, 255);
      for (final at in p) {
        final inked = (at.x - 120).abs() < 30 && (at.y - 120).abs() < 30;
        final color = inked ? ink : paper;
        if (palette) {
          at.index = color.single;
        } else {
          for (var c = 0; c < color.length; c++) {
            at[c] = color[c];
          }
        }
      }
      return p;
    }

    const byte = img.Format.uint8;
    final pictures = {
      'gray': picture(byte, [255], [0]),
      'gray, see-through': picture(byte, [0, 0], [0, 255]),
      'one bit': picture(img.Format.uint1, [1], [0]),
      'two bits': picture(img.Format.uint2, [3], [0]),
      '16 bits': picture(img.Format.uint16, [65535, 65535, 65535], [0, 0, 0]),
      'see-through': picture(byte, [0, 0, 0, 0], [0, 0, 0, 255]),
      'a palette': picture(byte, [1], [0], palette: true),
    };
    for (final MapEntry(key: name, value: picture) in pictures.entries) {
      final page = img.decodeJpg(
        await processScan(img.encodePng(picture), (
          corners: const [
            Offset.zero,
            Offset(1, 0),
            Offset(1, 1),
            Offset(0, 1),
          ],
          quarterTurns: 0,
          contrast: 1,
          blackAndWhite: false,
        )),
      )!;
      List<num> at(int x, int y) {
        final p = page.getPixel(x, y);
        return [p.r, p.g, p.b];
      }

      expect(at(20, 20), everyElement(greaterThan(245)), reason: name);
      expect(at(120, 120), everyElement(lessThan(10)), reason: name);
    }
  });

  test('a page is saved as the review shows it', () async {
    for (final bw in [true, false]) {
      for (final contrast in [0.5, 1.0, 1.2, 1.6, 2.0]) {
        for (final color in [(150, 150, 150), (100, 140, 150), (90, 90, 90)]) {
          final m = scanMatrix(contrast: contrast, bw: bw);
          final (r, g, b) = color;
          final shown = [
            for (final row in [0, 5, 10])
              (m[row] * r + m[row + 1] * g + m[row + 2] * b + m[row + 4]).clamp(
                0,
                255,
              ),
          ];
          final saved = await _saved(color, contrast: contrast, bw: bw);
          expect(saved, [
            for (final v in shown) closeTo(v, 4),
          ], reason: '$color at $contrast, black and white: $bw');
        }
      }
    }
  });
}
