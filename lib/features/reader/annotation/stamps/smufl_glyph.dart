/// A Bravura glyph: its codepoint, SMuFL description, and ink bounding
/// box in staff spaces from the glyph's origin (y up, as in SMuFL).
class SmuflGlyph {
  const SmuflGlyph(
    this.codepoint,
    this.description,
    this.left,
    this.bottom,
    this.right,
    this.top,
  );

  final int codepoint;
  final String description;
  final double left;
  final double bottom;
  final double right;
  final double top;

  String get char => String.fromCharCode(codepoint);
  double get width => right - left;
  double get height => top - bottom;
}
