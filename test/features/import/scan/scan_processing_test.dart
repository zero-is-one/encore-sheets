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
  test('gray paper turns white in black and white, as in the review', () async {
    expect(await _saved((179, 179, 179), contrast: 2, bw: true), [
      for (var i = 0; i < 3; i++) greaterThan(250),
    ]);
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
