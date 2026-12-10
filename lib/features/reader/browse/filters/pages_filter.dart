/// The Pages filter: a quick band ([PagesFilter.upTo], [PagesFilter.over])
/// or a custom range of page counts ([PagesFilter.between], both ends
/// included).
class PagesFilter {
  /// At most [max] pages.
  const PagesFilter.upTo(int this.max) : over = null, min = null;

  /// More than [over] pages.
  const PagesFilter.over(int this.over) : max = null, min = null;

  /// [min] to [max] pages.
  PagesFilter.between(int a, int b)
    : min = a < b ? a : b,
      max = a < b ? b : a,
      over = null;

  /// Lower end of a custom range (null: a quick band).
  final int? min;

  /// Upper end, included (null: no upper bound).
  final int? max;

  /// More than this many pages (an "Over" band).
  final int? over;

  bool get isRange => min != null;

  bool contains(int pages) =>
      (min == null || pages >= min!) &&
      (over == null || pages > over!) &&
      (max == null || pages <= max!);

  @override
  bool operator ==(Object other) =>
      other is PagesFilter &&
      other.min == min &&
      other.max == max &&
      other.over == over;

  @override
  int get hashCode => Object.hash(min, max, over);
}

/// The quick Pages bands offered for scores.
const scorePagesBands = [
  PagesFilter.upTo(2),
  PagesFilter.upTo(5),
  PagesFilter.upTo(10),
  PagesFilter.over(10),
];

/// Setlists add up their scores' pages, so their bands run higher.
const setlistPagesBands = [
  PagesFilter.upTo(20),
  PagesFilter.upTo(50),
  PagesFilter.over(50),
];
