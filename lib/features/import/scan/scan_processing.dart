import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'scan_models.dart';

/// The page found in a photo: its corners (see [pageCorners];
/// [wholePhotoCorners] when no page stands out), and the upright photo's
/// width over its height.
typedef FoundPage = ({List<Offset> corners, double aspect});

/// [photo]'s pixels in plain 8-bit color, on white where it lets through:
/// a picture file may be gray, one bit a pixel or transparent.
img.Image? _decode(Uint8List photo) {
  final img.Image? src;
  try {
    src = img.decodeImage(photo);
  } on Object {
    return null; // broken, or not what it looks like
  }
  return src == null ? null : _onWhite(src);
}

img.Image _onWhite(img.Image src) {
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

/// Reads [photo] for a scan: its bytes in a format [processScan] can read,
/// and the page in it. Null when it can't be read at all.
Future<(Uint8List, FoundPage)?> readPhoto(Uint8List photo) async {
  if (await findPage(photo) case final found?) return (photo, found);
  // A format only the system reads, such as HEIC on a Mac.
  final converted = await _systemDecoded(photo);
  if (converted == null) return null;
  final found = await findPage(converted);
  return found == null ? null : (converted, found);
}

/// [photo] as a JPEG, decoded by the system; null when it can't either.
Future<Uint8List?> _systemDecoded(Uint8List photo) async {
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
    _onWhite(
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

/// Finds the page in [photo]; null when it can't be read (see
/// [readPhoto]).
Future<FoundPage?> findPage(Uint8List photo) => compute(_findPage, photo);

FoundPage? _findPage(Uint8List photo) {
  final src = _decode(photo);
  if (src == null) return null;
  final upright = img.bakeOrientation(src);
  final small = img.copyResize(upright, width: 240);
  final w = small.width, h = small.height;
  final lum = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = small.getPixel(x, y);
      lum[y * w + x] = img.getLuminanceRgb(p.r, p.g, p.b).toDouble();
    }
  }
  return (
    corners: pageCorners(lum, w, h) ?? List.of(wholePhotoCorners),
    aspect: upright.width / upright.height,
  );
}

/// The page's corners in an RGB image (3 bytes a pixel, [width]×[height]),
/// as fractions clockwise from top-left, or null when no page stands out.
/// For live camera frames, which come small.
List<Offset>? pageCornersInRgb(Uint8List rgb, int width, int height) {
  final lum = Float64List(width * height);
  for (var i = 0; i < lum.length; i++) {
    final o = i * 3;
    lum[i] = 0.299 * rgb[o] + 0.587 * rgb[o + 1] + 0.114 * rgb[o + 2];
  }
  return pageCorners(lum, width, height);
}

/// The page's corners in a [w]×[h] grid of luminance values: the paper is
/// the large bright area, and its corners are the bright points furthest
/// towards each corner of the image. Null when no page stands out (it
/// fills the image, or nothing is bright).
List<Offset>? pageCorners(Float64List lum, int w, int h) {
  if (w < 2 || h < 2) return null;
  var sum = 0.0;
  var maxL = 0.0;
  for (final l in lum) {
    sum += l;
    if (l > maxL) maxL = l;
  }
  // Paper is brighter than the desk round it: well above the average.
  final mean = sum / lum.length;
  final cut = mean + (maxL - mean) * 0.25;
  var bright = 0;
  double? tl, tr, br, bl;
  Offset tlp = Offset.zero,
      trp = Offset.zero,
      brp = Offset.zero,
      blp = Offset.zero;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (lum[y * w + x] < cut) continue;
      bright++;
      final fx = x / (w - 1), fy = y / (h - 1);
      final p = Offset(fx, fy);
      if (tl == null || fx + fy < tl) (tl, tlp) = (fx + fy, p);
      if (tr == null || fx - fy > tr) (tr, trp) = (fx - fy, p);
      if (br == null || fx + fy > br) (br, brp) = (fx + fy, p);
      if (bl == null || fy - fx > bl) (bl, blp) = (fy - fx, p);
    }
  }
  // A flat image has no page; nor has one that is nearly all bright or
  // nearly all dark.
  final share = bright / lum.length;
  if (maxL - mean < 8 || share < 0.15 || share > 0.97) return null;
  return [tlp, trp, brp, blp];
}

/// Settings for turning a photo into a page.
typedef ScanLook = ({
  List<Offset> corners,
  int quarterTurns,
  double contrast,
  bool blackAndWhite,
});

/// [photo] straightened to its [ScanLook.corners], turned, and with the
/// contrast (and black and white) applied, as a JPEG.
Future<Uint8List> processScan(Uint8List photo, ScanLook look) =>
    compute(_process, (photo, look));

Uint8List _process((Uint8List, ScanLook) job) {
  final (photo, look) = job;
  final src = _decode(photo);
  if (src == null) return photo;
  var page = img.bakeOrientation(src);
  if (page.width > 2400) page = img.copyResize(page, width: 2400);
  final w = page.width - 1, h = page.height - 1;
  img.Point at(Offset f) => img.Point(f.dx * w, f.dy * h);
  final c = look.corners;
  // In pixels: a fraction is longer across than down in a landscape photo.
  double length(Offset d) => Offset(d.dx * w, d.dy * h).distance;
  final top = length(c[1] - c[0]);
  final side = length(c[3] - c[0]);
  final outW = top.round().clamp(200, 4000);
  final outH = side.round().clamp(200, 5000);
  page = img.copyRectify(
    page,
    topLeft: at(c[0]),
    topRight: at(c[1]),
    bottomRight: at(c[2]),
    bottomLeft: at(c[3]),
    interpolation: img.Interpolation.linear,
    toImage: img.Image(width: outW, height: outH),
  );
  if (look.quarterTurns % 4 != 0) {
    page = img.copyRotate(page, angle: 90 * (look.quarterTurns % 4));
  }
  // As the review shows it.
  final m = scanMatrix(contrast: look.contrast, bw: look.blackAndWhite);
  for (final p in page) {
    final (r, g, b) = (p.r, p.g, p.b);
    int mixed(int row) =>
        (m[row] * r + m[row + 1] * g + m[row + 2] * b + m[row + 4])
            .round()
            .clamp(0, 255);
    p.setRgb(mixed(0), mixed(5), mixed(10));
  }
  return img.encodeJpg(page, quality: 85);
}
