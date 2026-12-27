import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../../../core/system_picture.dart';

/// Longest side of a stamp picture, in pixels.
const stampImageMax = 480;

/// A picture ready to save as a stamp: a PNG and its width for its height.
typedef PreparedImage = ({Uint8List png, double aspect});

/// Turns a photo or image file into a stamp picture, off the UI thread:
/// shrunk to [stampImageMax], its paper made transparent and the rest
/// trimmed. [inkOnly] keeps only the dark marks, as a mask drawn in the
/// stamp's colour; otherwise only white paper goes and colours stay.
/// [paper], 0 to 1, is how much counts as paper: more takes away grayer
/// paper, and fainter marks with it. [turns] quarter turns it clockwise.
/// Null when the file isn't an image or nothing is left.
Future<PreparedImage?> prepareStampImage(
  Uint8List bytes, {
  required bool inkOnly,
  double paper = 0.5,
  int turns = 0,
}) async {
  final made = await compute(_prepare, (bytes, inkOnly, paper, turns));
  if (made != null || img.findDecoderForData(bytes) != null) return made;
  final converted = await systemDecoded(bytes);
  if (converted == null) return null;
  return compute(_prepare, (converted, inkOnly, paper, turns));
}

PreparedImage? _prepare((Uint8List, bool, double, int) job) =>
    prepareStampImageNow(job.$1, inkOnly: job.$2, paper: job.$3, turns: job.$4);

/// [prepareStampImage] on this thread (for tests).
PreparedImage? prepareStampImageNow(
  Uint8List bytes, {
  required bool inkOnly,
  double paper = 0.5,
  int turns = 0,
}) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Object {
    // A damaged file: some decoders throw.
    return null;
  }
  if (decoded == null) return null;
  var im = img.bakeOrientation(decoded);
  if (turns % 4 != 0) im = img.copyRotate(im, angle: 90 * (turns % 4));
  final long = math.max(im.width, im.height);
  if (long > stampImageMax) {
    im = im.width >= im.height
        ? img.copyResize(im, width: stampImageMax)
        : img.copyResize(im, height: stampImageMax);
  }
  im = im.convert(format: img.Format.uint8, numChannels: 4);
  // Lighter than [white] is paper; ink only fades in over 140 levels
  // below it, colours over 15. At 0.5 these are 215 and 250.
  final white = inkOnly ? 255 - 80 * paper : 265 - 30 * paper;
  var left = im.width, top = im.height, right = -1, bottom = -1;
  for (final p in im) {
    final l = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
    final a = p.a / 255;
    final double keep = inkOnly
        ? ((white - l) / 140).clamp(0, 1)
        : ((white - l) / 15).clamp(0, 1);
    final alpha = (keep * a * 255).round();
    if (inkOnly) {
      p
        ..r = 0
        ..g = 0
        ..b = 0;
    }
    p.a = alpha;
    if (alpha > 12) {
      left = math.min(left, p.x);
      right = math.max(right, p.x);
      top = math.min(top, p.y);
      bottom = math.max(bottom, p.y);
    }
  }
  if (right < left || bottom < top) return null;
  final cut = img.copyCrop(
    im,
    x: left,
    y: top,
    width: right - left + 1,
    height: bottom - top + 1,
  );
  return (
    png: Uint8List.fromList(img.encodePng(cut)),
    aspect: cut.width / cut.height,
  );
}
