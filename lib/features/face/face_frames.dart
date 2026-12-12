import 'dart:typed_data';

/// An upright RGB image made from a camera frame.
typedef RgbFrame = ({Uint8List rgb, int width, int height});

/// Width (or, turned sideways, height) the face landmarker gets at most:
/// plenty to find a face filling much of the frame, and a small part of
/// the work of converting a full camera frame on every check.
const faceFrameMaxSide = 320;

/// How an upright, shrunk output pixel (ox, oy) maps to a source pixel:
/// `sx = x0 + xx * ox + xy * oy`, `sy = y0 + yx * ox + yy * oy`, for an
/// image of [w]×[h] turned [turns] quarter turns clockwise and taking
/// every [step]th pixel. Also the output's size.
typedef _Walk = ({
  int x0,
  int xx,
  int xy,
  int y0,
  int yx,
  int yy,
  int width,
  int height,
});

_Walk _walk(int w, int h, int turns, int? maxSide) {
  final (uw, uh) = turns.isOdd ? (h, w) : (w, h);
  final longest = uw > uh ? uw : uh;
  final step = maxSide == null || longest <= maxSide
      ? 1
      : (longest + maxSide - 1) ~/ maxSide;
  // Rounded up: the last row and column taken are still inside.
  final ow = (uw + step - 1) ~/ step;
  final oh = (uh + step - 1) ~/ step;
  final (x0, xx, xy, y0, yx, yy) = switch (turns) {
    1 => (0, 0, step, h - 1, -step, 0),
    2 => (w - 1, -step, 0, h - 1, 0, -step),
    3 => (w - 1, 0, -step, 0, step, 0),
    _ => (0, step, 0, 0, 0, step),
  };
  return (
    x0: x0,
    xx: xx,
    xy: xy,
    y0: y0,
    yx: yx,
    yy: yy,
    width: ow,
    height: oh,
  );
}

/// An Android NV21 frame (a Y plane, then interleaved V and U at half
/// resolution, rows [stride] bytes apart) as upright RGB, turned [turns]
/// quarter turns clockwise. With [maxSide], shrunk (every nth pixel) so
/// neither side is longer: the picture keeps its shape, so positions
/// found in it, as fractions of its size, hold for the full frame.
RgbFrame nv21ToRgb(
  Uint8List bytes, {
  required int width,
  required int height,
  required int stride,
  int turns = 0,
  int? maxSide,
}) {
  final m = _walk(width, height, turns % 4, maxSide);
  final ow = m.width;
  final oh = m.height;
  final xx = m.xx;
  final yx = m.yx;
  final out = Uint8List(ow * oh * 3);
  final uvStart = stride * height;
  var o = 0;
  for (var oy = 0; oy < oh; oy++) {
    var sx = m.x0 + m.xy * oy;
    var sy = m.y0 + m.yy * oy;
    for (var ox = 0; ox < ow; ox++) {
      final y = bytes[sy * stride + sx];
      final uv = uvStart + (sy >> 1) * stride + (sx & ~1);
      final v = bytes[uv] - 128;
      final u = bytes[uv + 1] - 128;
      final r = y + ((359 * v) >> 8);
      final g = y - ((88 * u + 183 * v) >> 8);
      final b = y + ((454 * u) >> 8);
      // Uint8List keeps the low byte: clamp first.
      out[o++] = r < 0 ? 0 : (r > 255 ? 255 : r);
      out[o++] = g < 0 ? 0 : (g > 255 ? 255 : g);
      out[o++] = b < 0 ? 0 : (b > 255 ? 255 : b);
      sx += xx;
      sy += yx;
    }
  }
  return (rgb: out, width: ow, height: oh);
}

/// An Apple BGRA frame (rows [stride] bytes apart) as upright RGB, turned
/// [turns] quarter turns clockwise, shrunk as [nv21ToRgb] does with
/// [maxSide].
RgbFrame bgraToRgb(
  Uint8List bytes, {
  required int width,
  required int height,
  required int stride,
  int turns = 0,
  int? maxSide,
}) {
  final m = _walk(width, height, turns % 4, maxSide);
  final ow = m.width;
  final oh = m.height;
  final xx = m.xx;
  final yx = m.yx;
  final out = Uint8List(ow * oh * 3);
  var o = 0;
  for (var oy = 0; oy < oh; oy++) {
    var sx = m.x0 + m.xy * oy;
    var sy = m.y0 + m.yy * oy;
    for (var ox = 0; ox < ow; ox++) {
      final i = sy * stride + sx * 4;
      out[o++] = bytes[i + 2];
      out[o++] = bytes[i + 1];
      out[o++] = bytes[i];
      sx += xx;
      sy += yx;
    }
  }
  return (rgb: out, width: ow, height: oh);
}
