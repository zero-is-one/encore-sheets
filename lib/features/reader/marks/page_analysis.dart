import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// A page rendered small in greys, for finding where the music is.
class _Grey {
  _Grey(this.width, this.height, this.dark);

  final int width;
  final int height;

  /// One per pixel: ink (darker than paper).
  final Uint8List dark;

  bool at(int x, int y) => dark[y * width + x] == 1;
}

Future<_Grey?> _render(
  PdfPage page, {
  int width = 360,
  PdfPageRenderPriority? priority,
}) async {
  final height = (width * page.height / page.width).round();
  final img = await page.render(
    fullWidth: width.toDouble(),
    fullHeight: height.toDouble(),
    backgroundColor: 0xFFFFFFFF,
    priority: priority,
  );
  if (img == null) return null;
  try {
    final px = img.pixels;
    final dark = Uint8List(img.width * img.height);
    for (var i = 0; i < dark.length; i++) {
      final b = px[i * 4], g = px[i * 4 + 1], r = px[i * 4 + 2];
      // Luma below ~60%: ink, not paper grain or a scan's grey cast.
      if (r * 299 + g * 587 + b * 114 < 155000) dark[i] = 1;
    }
    return _Grey(img.width, img.height, dark);
  } finally {
    img.dispose();
  }
}

/// The box (page fractions) around everything printed on [page], with a
/// small margin: for Auto crop. The whole page if it's blank, or can't be
/// drawn ([printedArea]).
Future<Rect> contentBounds(PdfPage page) async =>
    await printedArea(page) ?? const Rect.fromLTRB(0, 0, 1, 1);

/// [contentBounds], or null when [page] can't be drawn: its document was
/// closed.
Future<Rect?> printedArea(PdfPage page) async {
  final g = await _render(page);
  if (g == null) return null;
  // A row or column counts as printed once a few pixels of it are ink,
  // so specks of dust on a scan don't stretch the box.
  final minRow = (g.width * 0.004).ceil().clamp(2, 1 << 20);
  final minCol = (g.height * 0.004).ceil().clamp(2, 1 << 20);
  int? top, bottom, left, right;
  for (var y = 0; y < g.height; y++) {
    var n = 0;
    for (var x = 0; x < g.width; x++) {
      if (g.at(x, y)) n++;
    }
    if (n >= minRow) {
      top ??= y;
      bottom = y;
    }
  }
  for (var x = 0; x < g.width; x++) {
    var n = 0;
    for (var y = 0; y < g.height; y++) {
      if (g.at(x, y)) n++;
    }
    if (n >= minCol) {
      left ??= x;
      right = x;
    }
  }
  if (top == null || left == null) return const Rect.fromLTRB(0, 0, 1, 1);
  const pad = 0.015;
  return Rect.fromLTRB(
    (left / g.width - pad).clamp(0, 1),
    (top / g.height - pad).clamp(0, 1),
    (right! / g.width + pad).clamp(0, 1),
    (bottom! / g.height + pad).clamp(0, 1),
  );
}

/// The systems on [page] (page fractions, top to bottom): bands of music
/// separated by white space, for Reflow. Thin bands (a title line, page
/// number, lyrics) join the band below them.
/// Drawn at low priority: the pages on screen and those drawn ahead go
/// first. Null when it can't be drawn: its document was closed.
Future<List<Rect>?> detectSystems(PdfPage page) async {
  final g = await _render(
    page,
    width: 300,
    priority: PdfPageRenderPriority.low,
  );
  if (g == null) return null;
  final ink = <bool>[];
  var minX = g.width, maxX = 0;
  for (var y = 0; y < g.height; y++) {
    var n = 0;
    for (var x = 0; x < g.width; x++) {
      if (g.at(x, y)) {
        n++;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
      }
    }
    ink.add(n > g.width * 0.006);
  }
  final minGap = (g.height * 0.012).ceil();
  final bands = <(int, int)>[];
  int? start;
  var gap = 0;
  for (var y = 0; y < g.height; y++) {
    if (ink[y]) {
      start ??= y;
      gap = 0;
    } else if (start != null) {
      gap++;
      if (gap >= minGap) {
        bands.add((start, y - gap));
        start = null;
      }
    }
  }
  if (start != null) bands.add((start, g.height - 1));
  // Join thin bands to the next one (or the last to the one before).
  final minHeight = g.height * 0.045;
  final joined = <(int, int)>[];
  (int, int)? carry;
  for (final b in bands) {
    final band = carry == null ? b : (carry.$1, b.$2);
    if (band.$2 - band.$1 < minHeight) {
      carry = band;
    } else {
      joined.add(band);
      carry = null;
    }
  }
  if (carry != null) {
    if (joined.isEmpty) {
      joined.add(carry);
    } else {
      joined[joined.length - 1] = (joined.last.$1, carry.$2);
    }
  }
  if (maxX <= minX) return const [];
  const pad = 0.008;
  return [
    for (final (t, b) in joined)
      Rect.fromLTRB(
        (minX / g.width - pad).clamp(0, 1),
        (t / g.height - pad).clamp(0, 1),
        (maxX / g.width + pad).clamp(0, 1),
        (b / g.height + pad).clamp(0, 1),
      ),
  ];
}
