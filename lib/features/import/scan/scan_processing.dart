import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'scan_models.dart';

/// The page's corners in [photo] (fractions, clockwise from top-left):
/// the paper is the large bright area, and its corners are the bright
/// points furthest towards each corner of the photo. Falls back to
/// [detectedCorners] when no page stands out.
Future<List<Offset>> findPageCorners(Uint8List photo) =>
    compute(_findCorners, photo);

List<Offset> _findCorners(Uint8List photo) {
  final src = img.decodeImage(photo);
  if (src == null) return List.of(detectedCorners);
  final small = img.copyResize(img.bakeOrientation(src), width: 240);
  final w = small.width, h = small.height;
  final lum = Float64List(w * h);
  var sum = 0.0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = small.getPixel(x, y);
      final l = img.getLuminanceRgb(p.r, p.g, p.b).toDouble();
      lum[y * w + x] = l;
      sum += l;
    }
  }
  // Paper is brighter than the desk round it: well above the average.
  final mean = sum / lum.length;
  var maxL = 0.0;
  for (final l in lum) {
    if (l > maxL) maxL = l;
  }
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
  // No clear page (it fills the photo, or nothing is bright): use the
  // whole photo, slightly inset.
  final share = bright / lum.length;
  if (share < 0.15 || share > 0.97) return List.of(detectedCorners);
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
  final src = img.decodeImage(photo);
  if (src == null) return photo;
  var page = img.bakeOrientation(src);
  if (page.width > 2400) page = img.copyResize(page, width: 2400);
  final w = page.width - 1, h = page.height - 1;
  img.Point at(Offset f) => img.Point(f.dx * w, f.dy * h);
  final c = look.corners;
  final top = (c[1] - c[0]).distance * w;
  final side = (c[3] - c[0]).distance * h;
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
  if (look.blackAndWhite) {
    page = img.grayscale(page);
    page = img.adjustColor(page, contrast: look.contrast * 1.8);
  } else {
    page = img.adjustColor(page, contrast: look.contrast);
  }
  return img.encodeJpg(page, quality: 85);
}
