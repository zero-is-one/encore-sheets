import 'dart:typed_data';

/// An upright RGB image made from a camera frame.
typedef RgbFrame = ({Uint8List rgb, int width, int height});

/// Where pixel (ox, oy) of the output comes from, for an image of
/// [w]×[h] turned [turns] quarter turns clockwise.
(int, int) _source(int ox, int oy, int w, int h, int turns) => switch (turns) {
  1 => (oy, h - 1 - ox),
  2 => (w - 1 - ox, h - 1 - oy),
  3 => (w - 1 - oy, ox),
  _ => (ox, oy),
};

/// Output size of a [w]×[h] image turned [turns] quarter turns.
(int, int) _size(int w, int h, int turns) => turns.isOdd ? (h, w) : (w, h);

/// An Android NV21 frame (a Y plane, then interleaved V and U at half
/// resolution, rows [stride] bytes apart) as upright RGB, turned [turns]
/// quarter turns clockwise.
RgbFrame nv21ToRgb(
  Uint8List bytes, {
  required int width,
  required int height,
  required int stride,
  int turns = 0,
}) {
  turns %= 4;
  final (ow, oh) = _size(width, height, turns);
  final out = Uint8List(ow * oh * 3);
  final uvStart = stride * height;
  var o = 0;
  for (var oy = 0; oy < oh; oy++) {
    for (var ox = 0; ox < ow; ox++) {
      final (sx, sy) = _source(ox, oy, width, height, turns);
      final y = bytes[sy * stride + sx];
      final uv = uvStart + (sy >> 1) * stride + (sx & ~1);
      final v = bytes[uv] - 128;
      final u = bytes[uv + 1] - 128;
      out[o++] = _clamp(y + ((359 * v) >> 8));
      out[o++] = _clamp(y - ((88 * u + 183 * v) >> 8));
      out[o++] = _clamp(y + ((454 * u) >> 8));
    }
  }
  return (rgb: out, width: ow, height: oh);
}

/// An Apple BGRA frame (rows [stride] bytes apart) as upright RGB, turned
/// [turns] quarter turns clockwise.
RgbFrame bgraToRgb(
  Uint8List bytes, {
  required int width,
  required int height,
  required int stride,
  int turns = 0,
}) {
  turns %= 4;
  final (ow, oh) = _size(width, height, turns);
  final out = Uint8List(ow * oh * 3);
  var o = 0;
  for (var oy = 0; oy < oh; oy++) {
    for (var ox = 0; ox < ow; ox++) {
      final (sx, sy) = _source(ox, oy, width, height, turns);
      final i = sy * stride + sx * 4;
      out[o++] = bytes[i + 2];
      out[o++] = bytes[i + 1];
      out[o++] = bytes[i];
    }
  }
  return (rgb: out, width: ow, height: oh);
}

int _clamp(int v) => v < 0 ? 0 : (v > 255 ? 255 : v);
