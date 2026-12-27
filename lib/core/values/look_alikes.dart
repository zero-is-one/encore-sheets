/// Finding values that are probably one thing spelled in several ways
/// ("Bach", "J.S. Bach", "Johann Sebastian Bach"). Only ever a suggestion:
/// it leans towards saying nothing, and the user decides.
library;

import 'dart:math' as math;

import 'value_match.dart';

/// Values that look like one: the one to keep is first (the fullest name,
/// or the most used genre or tag).
class LookAlikes {
  const LookAlikes({
    required this.values,
    required this.sameSurname,
    this.others = const [],
  });

  final List<String> values;

  /// They share a surname, and the first names or initials fit. False:
  /// they're spelled almost the same.
  final bool sameSurname;

  /// Values that one of these fits as well, so it may belong with those
  /// ("Schumann": Robert, or Clara?).
  final List<String> others;

  @override
  String toString() => '$values${others.isEmpty ? '' : ' or $others'}';
}

/// The look-alikes among [counts] (value → scores using it). [names]: the
/// values are people. [apart] says that two of them were marked as not the
/// same: they're never put together.
List<LookAlikes> findLookAlikes(
  Map<String, int> counts, {
  required bool names,
  bool Function(String a, String b)? apart,
}) {
  final all =
      [for (final e in counts.entries) ?_Value.of(e.key, e.value, name: names)]
        ..sort((a, b) {
          final byName = b.letters.compareTo(a.letters);
          if (byName != 0) return byName;
          final byUse = b.count.compareTo(a.count);
          return byUse != 0 ? byUse : a.text.compareTo(b.text);
        });
  final near = _nearKeys({for (final v in all) v.key.id: v.key}.values);

  // Each value joins the most used group whose every member it fits, so a
  // group never holds two that don't belong together.
  final groups = <_Group>[];
  final byKey = <String, List<_Group>>{};
  for (final v in all) {
    final fits = [
      for (final key in near[v.key.id]!)
        for (final g in byKey[key] ?? const <_Group>[])
          if (g.first.key.id == key &&
              g.values.every(
                (o) => o.fits(v) && !(apart?.call(o.text, v.text) ?? false),
              ))
            g,
    ];
    if (fits.isEmpty) {
      final g = _Group(v);
      groups.add(g);
      byKey.putIfAbsent(v.key.id, () => []).add(g);
      continue;
    }
    final best = fits.reduce((a, b) => b.count > a.count ? b : a);
    best.values.add(v);
    best.others.addAll([
      for (final g in fits)
        if (g != best) g.first.text,
    ]);
  }
  return [
    for (final g in groups)
      if (g.values.length > 1)
        LookAlikes(
          values: [for (final v in g.values) v.text],
          sameSurname: g.values.any((v) => v.letters != g.first.letters),
          others: g.others,
        ),
  ];
}

class _Group {
  _Group(this.first) : values = [first];

  final _Value first;
  final List<_Value> values;
  final List<String> others = [];

  int get count => values.fold(0, (n, v) => n + v.count);
}

/// What has to match, but for small differences: a surname, or all the
/// words of a genre or tag.
class _Key {
  _Key(this.words)
    : sounds = [for (final w in words) _sound(w)],
      id = words.join(' ') {
    for (final s in sounds) {
      for (final c in s.codeUnits) {
        letters |= 1 << (c % 32);
      }
    }
  }

  final List<String> words;
  final List<String> sounds;
  final String id;

  /// Which letters it has, to tell most keys apart at once.
  int letters = 0;

  late final int length = sounds.fold(0, (n, s) => n + s.length);

  bool alike(_Key o) {
    if (id == o.id) return true;
    if (words.join() == o.words.join()) return true;
    if (words.length != o.words.length) return false;
    for (var i = 0; i < words.length; i++) {
      if (!_nearWord(words[i], o.words[i], sounds[i], o.sounds[i])) {
        return false;
      }
    }
    return true;
  }
}

/// For each key, those like it (itself too).
Map<String, List<String>> _nearKeys(Iterable<_Key> keys) {
  final list = keys.toList()..sort((a, b) => a.length.compareTo(b.length));
  final out = {
    for (final k in list) k.id: [k.id],
  };
  for (var i = 0; i < list.length; i++) {
    final a = list[i];
    final slack = 2 * math.max(1, a.words.length);
    for (var j = i + 1; j < list.length; j++) {
      final b = list[j];
      if (b.length - a.length > slack) break;
      if (_bits(a.letters ^ b.letters) > 2 * slack || !a.alike(b)) continue;
      out[a.id]!.add(b.id);
      out[b.id]!.add(a.id);
    }
  }
  return out;
}

int _bits(int x) {
  var n = 0;
  for (var v = x; v != 0; v &= v - 1) {
    n++;
  }
  return n;
}

/// A first name, or the start of one ([short]: "J.", "Joh.").
typedef _Given = ({String text, bool short});

class _Value {
  _Value(this.text, this.count, this.key, {this.given = const [], this.suffix});

  final String text;
  final int count;
  final _Key key;

  /// A person's names before the surname, without "van" and the like.
  final List<_Given> given;

  /// "II", "Jr.": two people of one name.
  final String? suffix;

  /// How much of the first names it gives.
  late final int letters = given.fold(0, (n, g) => n + g.text.length);

  static _Value? of(String text, int count, {required bool name}) {
    final words = _words(text);
    if (words.isEmpty) return null;
    if (name && !_several.hasMatch(text)) {
      if (_person(text, count) case final p?) return p;
    }
    return _Value(text, count, _Key(words));
  }

  static _Value? _person(String text, int count) {
    final mixed = text.contains(RegExp(r'\p{Ll}', unicode: true));
    final parts = <_Given>[];
    for (final m in _nameWord.allMatches(text)) {
      final raw = m[1]!, word = foldValue(raw);
      if (mixed && raw.length <= 3 && raw.length > 1 && _capitals(raw)) {
        // "JS Bach". Not "II".
        if (_suffixes.contains(word)) {
          parts.add((text: word, short: false));
        } else {
          parts.addAll([
            for (final c in word.split('')) (text: c, short: true),
          ]);
        }
        continue;
      }
      parts.add((text: word, short: m[2] == '.' || word.length == 1));
    }
    String? suffix;
    if (parts.length > 1 && _suffixes.contains(parts.last.text)) {
      suffix = parts.removeLast().text;
    }
    if (parts.isEmpty) return null;
    final surname = parts.removeLast();
    // Initials alone, or a surname cut short.
    if (surname.short || surname.text.length < 2) return null;
    return _Value(
      text,
      count,
      _Key([surname.text]),
      given: [
        for (final p in parts)
          if (!_particles.contains(p.text)) p,
      ],
      suffix: suffix,
    );
  }

  /// Whether it can be the same as [o], their keys being alike.
  bool fits(_Value o) {
    if (!key.alike(o.key)) return false;
    if (suffix != null && o.suffix != null && suffix != o.suffix) return false;
    final (a, b) = given.length <= o.given.length
        ? (given, o.given)
        : (o.given, given);
    if (a.isEmpty) {
      // With no first name to go by, a surname that's only nearly the same
      // has to be a long one.
      return b.isEmpty ||
          key.sounds.join() == o.key.sounds.join() ||
          math.min(key.length, o.key.length) >= 8;
    }
    if (a.first.short && !_sameGiven(a.first, b.first)) return false;
    var i = 0;
    for (final g in b) {
      if (i < a.length && _sameGiven(a[i], g)) i++;
    }
    return i == a.length;
  }
}

bool _sameGiven(_Given a, _Given b) {
  if (a.short || b.short) {
    return a.short && b.text.startsWith(a.text) ||
        b.short && a.text.startsWith(b.text);
  }
  return _nearWord(a.text, b.text, _sound(a.text), _sound(b.text));
}

/// Whether two words are one but for spelling: they sound alike, one is
/// the other's plural, or they're a letter apart (two for long words).
/// Words with a digit in them only match themselves.
bool _nearWord(String a, String b, String soundA, String soundB) {
  if (a == b) return true;
  if (a.contains(_digit) || b.contains(_digit)) return false;
  final short = math.min(soundA.length, soundB.length);
  if (soundA == soundB && short >= 4) return true;
  if (_plural(a, b) || _plural(b, a)) return true;
  final most = short >= 9
      ? 2
      : short >= 6
      ? 1
      : 0;
  if (most == 0 || (soundA.length - soundB.length).abs() > most) return false;
  return editDistance(soundA, soundB) <= most;
}

bool _plural(String one, String many) =>
    one.length >= 3 &&
    (many == '${one}s' ||
        many == '${one}es' ||
        one.endsWith('y') && many == '${one.substring(0, one.length - 1)}ies');

/// [word] with letters that languages swap for one sound made the same:
/// "baroque" and "barock", "tchaikovsky" and "tchaikowski".
String _sound(String word) => word
    .replaceAll(RegExp(r'que$'), 'k')
    .replaceAll('ck', 'k')
    .replaceAll('ph', 'f')
    .replaceAll('c', 'k')
    .replaceAll('q', 'k')
    .replaceAll('y', 'i')
    .replaceAll('z', 's')
    .replaceAll('w', 'v')
    .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

bool _capitals(String s) =>
    s.toUpperCase() == s && s.toLowerCase() != s.toUpperCase();

List<String> _words(String s) => [
  for (final m in _word.allMatches(foldValue(s).replaceAll(_quote, ''))) m[0]!,
];

final _word = RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true);
final _nameWord = RegExp(r"([\p{L}\p{M}\p{N}'’]+)(\.?)", unicode: true);
final _digit = RegExp(r'\d');
final _quote = RegExp("['’]");

/// More than one person: compared as it stands.
final _several = RegExp(r'[/&+;]|\b(and|und|et|y|e|og|och|en)\b');

const _suffixes = {
  'i', 'ii', 'iii', 'iv', 'jr', 'sr', 'junior', 'senior', 'fils', 'pere', //
};

const _particles = {
  'van', 'von', 'v', 'de', 'den', 'der', 'del', 'della', 'di', 'da', 'du', //
  'la', 'le', 'ten', 'ter', 'zu',
};
