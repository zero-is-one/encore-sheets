import 'dart:ui';

/// A word printed on a page, and where: [box] is measured in page widths
/// from the top left corner, both across and down, so heights and gaps
/// compare.
class TextWord {
  const TextWord(this.text, this.box, {this.sure});

  final String text;
  final Rect box;

  /// How sure the reader is of it, 0 to 100; null when it doesn't say.
  final int? sure;

  @override
  String toString() => '$text@$box';
}

/// What the native readers answer (native/text_reader/text_reader.h) as
/// words, for a picture [width] pixels across.
List<TextWord> parseWords(String lines, int width) {
  final words = <TextWord>[];
  for (final line in lines.split('\n')) {
    final cells = line.split('\t');
    if (cells.length < 6) continue;
    final at = [for (final c in cells.take(4)) double.tryParse(c)];
    final text = cells.sublist(5).join(' ').trim();
    if (at.contains(null) || text.isEmpty) continue;
    final sure = int.tryParse(cells[4]) ?? -1;
    words.add(
      TextWord(
        text,
        Rect.fromLTRB(
          at[0]! / width,
          at[1]! / width,
          at[2]! / width,
          at[3]! / width,
        ),
        sure: sure < 0 ? null : sure,
      ),
    );
  }
  return words;
}

/// [words] in lines, top to bottom, each left to right: a word belongs to
/// the line it overlaps halfway or more. Side by side columns share lines.
List<List<TextWord>> linesOf(Iterable<TextWord> words) {
  final sorted = [...words]
    ..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
  final lines = <List<TextWord>>[];
  for (final w in sorted) {
    List<TextWord>? best;
    var most = 0.5;
    // The last few are near enough to be its line.
    for (final line in lines.reversed.take(4)) {
      // Its neighbor on the line: a photographed line may climb.
      final near = line.reduce(
        (a, b) =>
            (a.box.center.dx - w.box.center.dx).abs() <=
                (b.box.center.dx - w.box.center.dx).abs()
            ? a
            : b,
      );
      final top = near.box.top > w.box.top ? near.box.top : w.box.top;
      final bottom = near.box.bottom < w.box.bottom
          ? near.box.bottom
          : w.box.bottom;
      final least = near.box.height < w.box.height
          ? near.box.height
          : w.box.height;
      final share = least <= 0 ? 0.0 : (bottom - top) / least;
      if (share >= most) (best, most) = (line, share);
    }
    best == null ? lines.add([w]) : best.add(w);
  }
  for (final line in lines) {
    line.sort((a, b) => a.box.left.compareTo(b.box.left));
  }
  return lines;
}

/// The middle height of [words].
double middleHeight(List<TextWord> words) {
  final heights = [for (final w in words) w.box.height]..sort();
  return heights[heights.length ~/ 2];
}
