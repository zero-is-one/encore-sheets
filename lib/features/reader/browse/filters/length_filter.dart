/// The Length filter: a quick band ([LengthFilter.upTo], [LengthFilter.over])
/// or a custom range of minutes ([LengthFilter.between], both ends
/// included).
class LengthFilter {
  /// Lasts at most [max] minutes.
  const LengthFilter.upTo(int this.max) : over = null, min = null;

  /// Lasts longer than [over] minutes.
  const LengthFilter.over(int this.over) : max = null, min = null;

  /// Lasts [min] to [max] minutes.
  LengthFilter.between(int a, int b)
    : min = a < b ? a : b,
      max = a < b ? b : a,
      over = null;

  /// Lower end of a custom range (null: a quick band).
  final int? min;

  /// Upper end, included (null: no upper bound).
  final int? max;

  /// Longer than this many minutes (an "Over" band).
  final int? over;

  bool get isRange => min != null;

  bool contains(int minutes) =>
      (min == null || minutes >= min!) &&
      (over == null || minutes > over!) &&
      (max == null || minutes <= max!);

  @override
  bool operator ==(Object other) =>
      other is LengthFilter &&
      other.min == min &&
      other.max == max &&
      other.over == over;

  @override
  int get hashCode => Object.hash(min, max, over);
}

/// The quick Length bands offered for scores.
const scoreLengthBands = [
  LengthFilter.upTo(3),
  LengthFilter.upTo(5),
  LengthFilter.upTo(10),
  LengthFilter.over(10),
];

/// Setlists run longer than scores, so their bands differ.
const setlistLengthBands = [
  LengthFilter.upTo(30),
  LengthFilter.upTo(60),
  LengthFilter.over(60),
];
