import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// [photo] as a JPEG, decoded by the system, for a format only it reads (HEIC
/// on a Mac); null when it can't either.
Future<Uint8List?> systemDecoded(Uint8List photo) async {
  try {
    final codec = await instantiateImageCodecWithSize(
      await ImmutableBuffer.fromUint8List(photo),
      // As wide as photos are picked where the system can shrink them.
      getTargetSize: (w, _) => TargetImageSize(width: w > 3000 ? 3000 : w),
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final pixels = await image.toByteData(
          format: ImageByteFormat.rawStraightRgba,
        );
        if (pixels == null) return null;
        return await compute(_jpegOf, (pixels, image.width, image.height));
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  } on Object {
    return null;
  }
}

Uint8List _jpegOf((ByteData, int, int) rgba) {
  final (pixels, width, height) = rgba;
  return img.encodeJpg(
    onWhite(
      img.Image.fromBytes(
        width: width,
        height: height,
        bytes: pixels.buffer,
        numChannels: 4,
      ),
    ),
    quality: 90,
  );
}

/// [src] in plain 8-bit color, on white where it lets through.
img.Image onWhite(img.Image src) {
  if (src.format == img.Format.uint8 &&
      src.numChannels == 3 &&
      !src.hasPalette) {
    return src;
  }
  final flat = img.Image(width: src.width, height: src.height, exif: src.exif);
  // One channel is gray, two are gray and how solid it is.
  final channels = src.numChannels;
  for (final p in src) {
    final solid = switch (channels) {
      2 => p[1] / p.maxChannelValue,
      4 => p.aNormalized,
      _ => 1,
    };
    int onWhite(num v) => (255 * (1 + (v - 1) * solid)).round().clamp(0, 255);
    final r = onWhite(p.rNormalized);
    final gray = channels < 3;
    flat.setPixelRgb(
      p.x,
      p.y,
      r,
      gray ? r : onWhite(p.gNormalized),
      gray ? r : onWhite(p.bNormalized),
    );
  }
  return flat;
}
