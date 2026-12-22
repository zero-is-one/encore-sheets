/// Matching typed text against the values a library already uses
/// (composers, genres, tags…), for the values fields' suggestions.
library;

/// [s] trimmed, in lower case and without accents, so "faure" is "Fauré"
/// and "Recital" is "recital".
String foldValue(String s) {
  final lower = s.trim().toLowerCase();
  // Plain ASCII (most text) has no accents to take off.
  if (!lower.codeUnits.any((c) => c > 0x7f)) return lower;
  final out = StringBuffer();
  var latin = false;
  for (final r in lower.runes) {
    // An accent kept as a character of its own, after its letter (names
    // from a Mac's files). Other scripts keep theirs: it can be another
    // letter there.
    if (latin && r >= 0x0300 && r <= 0x036F) continue;
    final c = String.fromCharCode(r);
    final plain = _plain[c] ?? c;
    final end = plain.codeUnitAt(plain.length - 1);
    latin = end >= 0x61 && end <= 0x7A;
    out.write(plain);
  }
  return out.toString();
}

/// Whether [a] and [b] are the same value but for case and accents.
bool sameValue(String a, String b) => foldValue(a) == foldValue(b);

const _accented = {
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđ',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'i': 'ìíîïĩīĭįı',
  'l': 'ĺļľŀł',
  'n': 'ñńņňŉ',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşšș',
  't': 'ţťŧț',
  'u': 'ùúûüũūŭůűų',
  'y': 'ýÿŷ',
  'z': 'źżž',
  'ss': 'ß',
  'ae': 'æ',
  'oe': 'œ',
};

final Map<String, String> _plain = {
  for (final e in _accented.entries)
    for (final c in e.value.split('')) c: e.key,
};

/// One suggested value and how many scores use it.
typedef ValueMatch = ({String value, int count});

/// The values of [vocab] (value → scores using it) containing [query],
/// leaving out [picked]: those starting with it (or with a word starting
/// with it) first, then the most used. An empty [query] gives the most
/// used. At most [max].
List<ValueMatch> matchValues(
  Map<String, int> vocab,
  String query, {
  Iterable<String> picked = const [],
  int max = 8,
}) {
  final q = foldValue(query);
  final taken = {for (final p in picked) foldValue(p)};
  final found = <(ValueMatch, bool)>[];
  for (final e in vocab.entries) {
    final f = foldValue(e.key);
    if (taken.contains(f) || !f.contains(q)) continue;
    final starts = f.startsWith(q) || f.split(' ').any((w) => w.startsWith(q));
    found.add(((value: e.key, count: e.value), starts));
  }
  found.sort((a, b) {
    if (a.$2 != b.$2) return a.$2 ? -1 : 1;
    final byUse = b.$1.count.compareTo(a.$1.count);
    return byUse != 0
        ? byUse
        : a.$1.value.toLowerCase().compareTo(b.$1.value.toLowerCase());
  });
  return [for (final m in found.take(max)) m.$1];
}

/// The value of [vocab] that [typed] is, but for case or accents
/// ("recital" → "Recital"), or null.
String? vocabSpelling(Map<String, int> vocab, String typed) {
  final f = foldValue(typed);
  if (f.isEmpty) return null;
  for (final v in vocab.keys) {
    if (foldValue(v) == f) return v;
  }
  return null;
}

/// A value of [vocab] that [typed] is probably a misspelling of: one or
/// two letters apart ("Rachmaninov" → "Rachmaninoff"), the closest first.
/// Null when [typed] is short, already a value, or near none.
String? nearValue(Map<String, int> vocab, String typed) {
  final t = foldValue(typed);
  if (t.length < 4 || vocabSpelling(vocab, typed) != null) return null;
  String? best;
  var bestDistance = 3;
  for (final v in vocab.keys) {
    final f = foldValue(v);
    if ((f.length - t.length).abs() >= bestDistance) continue;
    final d = editDistance(f, t);
    if (d < bestDistance) {
      best = v;
      bestDistance = d;
    }
  }
  return best;
}

/// How many letters must be added, removed or changed to turn [a] into
/// [b] (Levenshtein distance).
int editDistance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final row = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      final del = prev[j] + 1, ins = row[j - 1] + 1, sub = prev[j - 1] + cost;
      row[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
    }
    prev = row;
  }
  return prev[b.length];
}
