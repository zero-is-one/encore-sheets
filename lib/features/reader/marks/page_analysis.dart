import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'systems/page_ink.dart';
import 'systems/system_finder.dart';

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

/// The systems on [page] (page fractions, top to bottom), for Reflow: found
/// by their staves ([findSystems]), or on a page without any (a chord sheet)
/// by the white space between bands of print ([whiteSpaceBands]).
/// Drawn at low priority: the pages on screen and those drawn ahead go
/// first. Null when it can't be drawn: its document was closed.
Future<List<Rect>?> detectSystems(PdfPage page) async {
  // As fine as an A4 page 1000 across, whatever the page's shape: enough
  // for the staff lines of a study score.
  final scale = 1190 / math.sqrt(page.width * page.height);
  final img = await page.render(
    fullWidth: (page.width * scale).roundToDouble(),
    fullHeight: (page.height * scale).roundToDouble(),
    backgroundColor: 0xFFFFFFFF,
    priority: PdfPageRenderPriority.low,
  );
  if (img == null) return null;
  final TransferableTypedData pixels;
  final int width, height;
  try {
    pixels = TransferableTypedData.fromList([img.pixels]);
    (width, height) = (img.width, img.height);
  } finally {
    img.dispose();
  }
  return await _findOffThread(width, height, pixels) ??
      // A little wider than older versions left them, so they aren't taken
      // for theirs and looked for at every start ([maybeWhiteSpaceBands]).
      await whiteSpaceBands(page, pad: _bandsPad + 0.0005);
}

Future<List<Rect>?> _findOffThread(
  int width,
  int height,
  TransferableTypedData bgra,
) => Isolate.run(() {
  final pixels = bgra.materialize().asUint8List();
  return findSystems(PageGrey.ofBgra(width, height, pixels));
});

/// [saved], the systems kept for [page], found again when they're as
/// [whiteSpaceBands] left them, which older versions went by alone: it took
/// several lines of one staff for one. Systems set by hand stay. Null when
/// the page can't be drawn.
Future<List<Rect>?> refindSystems(PdfPage page, List<Rect> saved) async {
  final bands = await whiteSpaceBands(page);
  if (bands == null) return null;
  bool near(double a, double b) => (a - b).abs() < 1e-6;
  final untouched =
      bands.length == saved.length &&
      bands.indexed.every((e) {
        final (a, b) = (e.$2, saved[e.$1]);
        return near(a.left, b.left) &&
            near(a.top, b.top) &&
            near(a.right, b.right) &&
            near(a.bottom, b.bottom);
      });
  return untouched ? await detectSystems(page) : saved;
}

const _bandsWidth = 300;
const _bandsPad = 0.008;

/// Whether [saved] may be from [whiteSpaceBands]: every edge lies on a pixel
/// of the small picture it looks at. Quick, so [refindSystems] needn't draw
/// every page each time.
bool maybeWhiteSpaceBands(PdfPage page, List<Rect> saved) {
  final height = (_bandsWidth * page.height / page.width).round();
  bool on(double edge, double pad, int size) {
    if (edge <= 0 || edge >= 1) return true;
    final at = (edge + pad) * size;
    return (at - at.round()).abs() < 1e-4;
  }

  return saved.isNotEmpty &&
      saved.every(
        (r) =>
            on(r.left, _bandsPad, _bandsWidth) &&
            on(r.right, -_bandsPad, _bandsWidth) &&
            on(r.top, _bandsPad, height) &&
            on(r.bottom, -_bandsPad, height),
      );
}

/// Bands of print on [page] (page fractions, top to bottom) separated by
/// white space. Thin bands (a title line, page number, lyrics) join the band
/// below them. Null when it can't be drawn.
Future<List<Rect>?> whiteSpaceBands(
  PdfPage page, {
  double pad = _bandsPad,
}) async {
  final g = await _render(
    page,
    width: _bandsWidth,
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
