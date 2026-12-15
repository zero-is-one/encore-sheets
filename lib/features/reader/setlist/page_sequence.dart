/// A position refers to an occurrence, even when a score appears twice.
typedef PiecePage = ({int piece, int page});

/// Walk only the entries touched by a turn. Zero means failed, null means
/// unknown length. Negative pages in a pending entry count from its end.
PiecePage? movePages({
  required PiecePage from,
  required int delta,
  required int length,
  required int? Function(int) count,
}) {
  var i = from.piece;
  var p = from.page + delta;
  if (p < 0) {
    while (--i >= 0) {
      final n = count(i);
      if (n == null) return (piece: i, page: p);
      p += n;
      if (p >= 0) return (piece: i, page: p);
    }
  } else {
    while (i < length) {
      final n = count(i);
      if (n == null || p < n) return (piece: i, page: p);
      p -= n;
      i++;
    }
  }
  return null;
}
