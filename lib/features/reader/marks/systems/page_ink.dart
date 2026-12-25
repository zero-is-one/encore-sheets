import 'dart:math' as math;
import 'dart:typed_data';

/// A page in greys: one byte per pixel, 0 black to 255 white.
class PageGrey {
  const PageGrey(this.width, this.height, this.luma);

  /// A drawn page's [bgra] pixels in greys.
  factory PageGrey.ofBgra(int width, int height, Uint8List bgra) {
    final luma = Uint8List(width * height);
    for (var i = 0; i < luma.length; i++) {
      final at = i * 4;
      luma[i] = (bgra[at] * 29 + bgra[at + 1] * 150 + bgra[at + 2] * 77) >> 8;
    }
    return PageGrey(width, height, luma);
  }

  final int width;
  final int height;
  final Uint8List luma;
}

/// Which pixels of a page are printed on.
class PageInk {
  PageInk._(this._page, this._ink, this.lines);

  /// Ink is what's darker than the paper around it, not darker than one
  /// level for the whole page: a scan's shadow or a yellowed edge stays
  /// paper, and a thin staff line that came out pale is still ink.
  factory PageInk.of(PageGrey page) {
    final w = page.width, h = page.height;
    final luma = page.luma;
    // The mean is of the square [reach] around each pixel: each column's sum
    // is kept up from row to row, and [sums] adds those up along the row, so
    // any square takes two reads.
    final reach = math.max(8, w ~/ 40);
    final columns = Uint32List(w);
    final sums = Uint32List(w + 1);
    void addRow(int y, int sign) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        columns[x] += sign * luma[row + x];
      }
    }

    for (var y = 0; y < math.min(reach, h); y++) {
      addRow(y, 1);
    }
    final ink = Uint8List(w * h);
    // Never two in a column next to each other, so half the page is room.
    final lines = Uint32List(w * h ~/ 2 + w);
    var found = 0;
    for (var y = 0; y < h; y++) {
      if (y + reach < h) addRow(y + reach, 1);
      if (y > reach) addRow(y - reach - 1, -1);
      final rows = math.min(h, y + reach + 1) - math.max(0, y - reach);
      var along = 0;
      for (var x = 0; x < w; x++) {
        along += columns[x];
        sums[x + 1] = along;
      }
      final row = y * w;
      for (var x = 0; x < w; x++) {
        final v = luma[row + x];
        // Too light to be below 93% of anything: most of a clean page.
        if (v >= 238) continue;
        final l = math.max(0, x - reach), r = math.min(w, x + reach + 1);
        final sum = sums[r] - sums[l];
        final size = rows * (r - l);
        final part = v * 100 * size;
        // Below 87% of the mean around it; black is ink wherever it is.
        if (v < 70 || part < sum * 87) ink[row + x] = 1;
        // A line is darker than what's around it, too: a JPEG leaves faint
        // ripples halfway between lines.
        if (part < sum * 93 && _isLine(luma, w, h, x, y, sum * 0.12 / size)) {
          lines[found++] = row + x;
        }
      }
    }
    return PageInk._(page, ink, Uint32List.sublistView(lines, 0, found));
  }

  /// The darkest pixel across a thin level line: paper ([clear]
  /// lighter) comes soon above and below. Finds lines a blurred scan has run
  /// together, and none in beams and note heads.
  static bool _isLine(
    Uint8List luma,
    int w,
    int h,
    int x,
    int y,
    double clear,
  ) {
    final i = y * w + x;
    if (y == 0 || y == h - 1) return false;
    if (luma[i] > luma[i - w] || luma[i] >= luma[i + w]) return false;
    final paper = luma[i] + clear;
    bool paperWithin(int step) {
      for (var n = 1; n <= 4; n++) {
        final at = y + n * step;
        if (at < 0 || at >= h) return false;
        if (luma[at * w + x] >= paper) return true;
      }
      return false;
    }

    return paperWithin(-1) && paperWithin(1);
  }

  final PageGrey _page;
  final Uint8List _ink;

  int get width => _page.width;
  int get height => _page.height;

  /// The pixels thin level lines run through ([_isLine]), as y * [width] + x,
  /// in order. Few of a page's pixels, so looking for staves goes by these.
  final Uint32List lines;

  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < width && y < height && _ink[y * width + x] == 1;

  /// The mean of column [x] from row [top] up to [bottom]: 0 black, 255 white.
  double lightness(int x, int top, int bottom) {
    var sum = 0;
    for (var y = top; y < bottom; y++) {
      sum += _page.luma[y * width + x.clamp(0, width - 1)];
    }
    return sum / (bottom - top);
  }

  /// How many pixels of row [y] from [left] up to [right] are ink.
  int inRow(int y, int left, int right) {
    var n = 0;
    for (var i = y * width + left; i < y * width + right; i++) {
      n += _ink[i];
    }
    return n;
  }

  /// How many pixels of each column are ink from row [top] up to [bottom],
  /// added to [counts]. Row by row: far quicker than down each column.
  void addColumns(Uint32List counts, int top, int bottom) {
    for (var y = top; y < bottom; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        counts[x] += _ink[row + x];
      }
    }
  }
}
