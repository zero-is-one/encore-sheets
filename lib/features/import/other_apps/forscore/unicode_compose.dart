import 'compose_table.dart';

/// Decomposed letter + marks → the composed letter, from [composePairs].
final Map<String, String> _compose = () {
  final m = <String, String>{};
  for (final line in composePairs) {
    for (final pair in line.split(' ')) {
      final runes = pair.runes.toList();
      m[String.fromCharCodes(runes.skip(1))] = String.fromCharCode(runes[0]);
    }
  }
  return m;
}();

/// The longest decomposition in the table, in UTF-16 units.
final int _longest = _compose.keys.fold(
  0,
  (a, k) => k.length > a ? k.length : a,
);

bool _mark(int c) => (c >= 0x300 && c <= 0x36f) || c == 0x3099 || c == 0x309a;

bool _jamo(int c) => c >= 0x1100 && c <= 0x11ff;

/// [s] with decomposed letters composed again (close to Unicode NFC):
/// Apple file systems store names decomposed (`E` + `´`), while most text
/// has `É`. Covers Latin, Greek, Cyrillic, kana and Hangul.
String composeUnicode(String s) {
  final units = s.codeUnits;
  if (!units.any((c) => _mark(c) || _jamo(c))) return s;
  final out = StringBuffer();
  var i = 0;
  while (i < units.length) {
    final c = units[i];
    // Hangul: leading consonant + vowel (+ trailing consonant).
    if (c >= 0x1100 && c <= 0x1112 && i + 1 < units.length) {
      final v = units[i + 1];
      if (v >= 0x1161 && v <= 0x1175) {
        var t = 0;
        if (i + 2 < units.length &&
            units[i + 2] >= 0x11a8 &&
            units[i + 2] <= 0x11c2) {
          t = units[i + 2] - 0x11a7;
        }
        out.writeCharCode(0xac00 + ((c - 0x1100) * 21 + (v - 0x1161)) * 28 + t);
        i += t > 0 ? 3 : 2;
        continue;
      }
    }
    var matched = false;
    final most = units.length - i < _longest ? units.length - i : _longest;
    for (var n = most; n >= 2; n--) {
      final composed = _compose[s.substring(i, i + n)];
      if (composed != null) {
        out.write(composed);
        i += n;
        matched = true;
        break;
      }
    }
    if (!matched) {
      out.writeCharCode(c);
      i++;
    }
  }
  return out.toString();
}
