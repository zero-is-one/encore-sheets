import 'chordpro.dart';

/// Where to break [s] so its start is at most [most] characters: after the
/// last space that allows it, else in the middle of a word (but not of a
/// character).
int _breakAt(String s, int most, {bool Function(int at)? allowed}) {
  if (s.length <= most) return s.length;
  bool ok(int at) => allowed == null || allowed(at);
  for (var at = most; at > 0; at--) {
    if (s[at - 1] == ' ' && s.substring(0, at).trim().isNotEmpty && ok(at)) {
      return at;
    }
  }
  for (var at = most; at > 0; at--) {
    if (!_joined(s.codeUnitAt(at)) && ok(at)) return at;
  }
  return most;
}

/// Whether [unit] belongs with the character before it: the second half of
/// a pair, a combining accent, or a joiner.
bool _joined(int unit) =>
    (unit >= 0xDC00 && unit <= 0xDFFF) ||
    (unit >= 0x300 && unit <= 0x36F) ||
    (unit >= 0xFE00 && unit <= 0xFE0F) ||
    unit == 0x200D;

/// [s] in pieces of at most [most] characters, none of it left out.
List<String> textPieces(String s, int most) {
  final out = <String>[];
  var rest = s;
  while (rest.length > most) {
    final at = _breakAt(rest, most);
    out.add(rest.substring(0, at));
    rest = rest.substring(at);
  }
  return out..add(rest);
}

/// [line] in rows of at most [columns] characters, each with the chords
/// over its own words. A chord is never broken in two, unless it's longer
/// than a row.
List<LyricLine> lyricRows(LyricLine line, int columns) {
  final out = <LyricLine>[];
  var lyrics = line.lyrics, chords = line.chords;
  String from(String s, int at) => at < s.length ? s.substring(at) : '';
  while (lyrics.length > columns || chords.length > columns) {
    final wide = lyrics.length > chords.length
        ? lyrics
        : lyrics.padRight(chords.length);
    final at = _breakAt(
      wide,
      columns,
      allowed: (i) =>
          i >= chords.length || chords[i - 1] == ' ' || chords[i] == ' ',
    );
    out.add(
      LyricLine(
        lyrics.length > at ? lyrics.substring(0, at) : lyrics,
        chords: (chords.length > at ? chords.substring(0, at) : chords)
            .trimRight(),
        chorus: line.chorus,
      ),
    );
    lyrics = from(lyrics, at);
    chords = from(chords, at);
  }
  return out..add(LyricLine(lyrics, chords: chords, chorus: line.chorus));
}
