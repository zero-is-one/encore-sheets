import 'scroll_pages.dart';

/// One setlist piece in a [ScrollRun]: its place in the setlist and where
/// its pages sit, from its own first page's top.
typedef RunPiece = ({int index, ScrollPages pages});

/// A place in a [ScrollRun]: the piece ([slot] in [ScrollRun.pieces]), the
/// page in it, and how far down that page (0–1, the gap under it
/// included).
typedef RunPlace = ({int index, int page, double t});

/// Setlist pieces as one scrolling list (Scroll view): each piece's pages
/// under the last piece's, a gap apart, so a setlist scrolls as one long
/// score. Offsets are from the top of the [anchor] piece's first page;
/// the pieces before it sit above 0, so pieces added or dropped at either
/// end never move the ones in between.
///
/// [pieces] runs in setlist order and holds [anchor]. Only the pieces near
/// the one showing are in it, however long the setlist.
class ScrollRun {
  ScrollRun(this.pieces, {required this.anchor})
    : assert(pieces.any((p) => p.index == anchor)) {
    final a = pieces.indexWhere((p) => p.index == anchor);
    final tops = List<double>.filled(pieces.length, 0);
    var y = 0.0;
    for (var s = a; s < pieces.length; s++) {
      tops[s] = y;
      y += pieces[s].pages.end;
    }
    end = y;
    y = 0;
    for (var s = a - 1; s >= 0; s--) {
      y -= pieces[s].pages.end;
      tops[s] = y;
    }
    start = y;
    this.tops = tops;
    anchorSlot = a;
  }

  final List<RunPiece> pieces;

  /// The setlist index of the piece whose first page's top is offset 0.
  final int anchor;

  /// [anchor]'s place in [pieces].
  late final int anchorSlot;

  /// Each piece's first page's top.
  late final List<double> tops;

  /// The first piece's top, and past the last piece's last page and gap.
  late final double start;
  late final double end;

  /// The slot in [pieces] of setlist piece [index], or null.
  int? slotOf(int index) {
    for (var s = 0; s < pieces.length; s++) {
      if (pieces[s].index == index) return s;
    }
    return null;
  }

  /// Setlist piece [index]'s first page's top, or null when it isn't in
  /// the run.
  double? topOf(int index) => switch (slotOf(index)) {
    final s? => tops[s],
    null => null,
  };

  /// The slot of the piece under [y] (the first before the start, the
  /// last past the end).
  int slotAt(double y) {
    var lo = 0;
    var hi = pieces.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (tops[mid] <= y) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// The piece (its slot) and the page in it under [y].
  ({int slot, int page}) locate(double y) {
    final s = slotAt(y);
    return (slot: s, page: pieces[s].pages.pageAt(y - tops[s]));
  }

  /// Page [page]'s top in the piece at [slot]; the next piece's top past
  /// its last page.
  double pageTop(int slot, int page) =>
      tops[slot] + pieces[slot].pages.topOf(page);

  /// [y] as a place in the music, so it survives a new width.
  RunPlace placeAt(double y) {
    final s = slotAt(y);
    final a = pieces[s].pages.anchorAt(y - tops[s]);
    return (index: pieces[s].index, page: a.page, t: a.t);
  }

  /// The offset of a [placeAt] result in this run; null when its piece
  /// isn't in it.
  double? yOf(RunPlace place) {
    final s = slotOf(place.index);
    if (s == null) return null;
    return tops[s] + pieces[s].pages.yOf((page: place.page, t: place.t));
  }

  /// The turn stops near [offset]: the tops of the page there and its
  /// neighbours, across a piece's end into the next or the one before,
  /// and with [splitOf] their split lines (fractions of each page's
  /// height; null for a page that doesn't stop at its split), [splitShift]
  /// further down. Only those, however long the run.
  List<double> nearbyStops(
    double offset, {
    double? Function(int index, int page)? splitOf,
    double splitShift = 0,
  }) {
    final s = slotAt(offset);
    final out = <double>[];
    void add(int slot, int page) {
      final pages = pieces[slot].pages;
      if (page < 0 || page >= pages.count) return;
      final top = tops[slot] + pages.tops[page];
      out.add(top);
      if (splitOf?.call(pieces[slot].index, page) case final f?) {
        out.add(top + f * pages.heights[page] + splitShift);
      }
    }

    final pages = pieces[s].pages;
    final page = pages.pageAt(offset - tops[s]);
    for (var p = page - 1; p <= page + 1; p++) {
      add(s, p);
    }
    // Over the first page: the last page of the piece before. Under the
    // last: the first of the piece after.
    if (page <= 0 && s > 0) add(s - 1, pieces[s - 1].pages.count - 1);
    if (page >= pages.count - 2 && s + 1 < pieces.length) add(s + 1, 0);
    return out;
  }
}
