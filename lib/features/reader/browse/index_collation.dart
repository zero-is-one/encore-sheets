import 'package:flutter/foundation.dart';

import '../../../core/l10n/app_locale.dart';
import '../../../l10n/app_localizations.dart';
import '../settings/app_prefs.dart' show appLanguage;

// Sorting titles, and the index rail's letters, in every script the app
// speaks. Each script sorts in its own alphabet's order with accents and
// vowel marks set aside; the app's language picks the few local rules
// (Swedish å ä ö after z, Danish æ ø å, Ukrainian ґ є і ї) and which
// alphabet the rail shows first. Kana file under their row (あ か さ …),
// Hangul under its first consonant, and Chinese characters together.

/// The language the index follows; the app's when null.
@visibleForTesting
String? indexLanguageOverride;

String? _languageFor;
String _language = 'en';

String get _lang {
  if (indexLanguageOverride case final l?) return l;
  final v = appLanguage.value;
  if (v != _languageFor) {
    _languageFor = v;
    try {
      _language =
          (localeForLanguage(v) ??
                  resolveAppLocale(
                    PlatformDispatcher.instance.locales,
                    AppLocalizations.supportedLocales,
                  ))
              .languageCode;
    } on Object {
      _language = 'en'; // no binding (unit tests)
    }
  }
  return _language;
}

/// The language sorting and the index rail follow now: what's sorted for
/// one is out of date in another.
String get indexLanguage => _lang;

const _latinAccents = {
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđð',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥħ',
  'i': 'ìíîïĩīĭįı',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľŀł',
  'n': 'ñńņň',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşšș',
  't': 'ţťŧț',
  'u': 'ùúûüũūŭůűų',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
  // Greek accents and final sigma.
  'α': 'ά',
  'ε': 'έ',
  'η': 'ή',
  'ι': 'ίϊΐ',
  'ο': 'ό',
  'υ': 'ύϋΰ',
  'ω': 'ώ',
  'σ': 'ς',
  // Hebrew final letters.
  'כ': 'ך',
  'מ': 'ם',
  'נ': 'ן',
  'פ': 'ף',
  'צ': 'ץ',
  // Arabic letter forms.
  'ا': 'أإآٱ',
  'ه': 'ة',
  'ي': 'ى',
  // Russian ё sorts with е.
  'е': 'ё',
};

final _fold = {
  for (final e in _latinAccents.entries)
    for (final ch in e.value.split('')) ch: e.key,
};

const _expand = {'ß': 'ss', 'æ': 'ae', 'œ': 'oe', 'þ': 'th'};

/// Letters some languages keep apart, after z, in this order.
const _nordic = {'sv': 'åäö', 'fi': 'åäö', 'da': 'æøå', 'nb': 'æøå'};

/// Their neighbours' spellings, sorted as the local letter.
const _nordicAlias = {
  'sv': {'æ': 'ä', 'ø': 'ö'},
  'fi': {'æ': 'ä', 'ø': 'ö'},
  'da': {'ä': 'æ', 'ö': 'ø'},
  'nb': {'ä': 'æ', 'ö': 'ø'},
};

/// After z in a sort key: the [_nordic] letters, in order.
const _afterZ = 0x7B;

/// Russian and Ukrainian letters in one alphabet order (each language has
/// only its own); a sort key holds them from [_cyrillicBase].
const _cyrillic = 'абвгґдеєжзиіїйклмнопрстуфхцчшщъыьэюя';
const _cyrillicBase = 0xE000;

bool _isMark(int r) =>
    (r >= 0x0300 && r <= 0x036F) || // combining accents
    (r >= 0x0591 && r <= 0x05C7) || // Hebrew points
    (r >= 0x064B && r <= 0x065F) || // Arabic vowel marks
    r == 0x0670 ||
    r == 0x0640; // Arabic tatweel

/// [text] as it sorts: lowercased, accents and marks set aside, each
/// script's letters in its alphabet's order.
String sortKey(String text) {
  final lang = _lang;
  if (lang != _keysFor) {
    _keys.clear();
    _keysFor = lang;
  }
  if (_keys[text] case final k?) return k;
  // A big library's titles, composers and surnames all fit.
  if (_keys.length > 50000) _keys.clear();
  return _keys[text] = _buildKey(text, lang);
}

/// Sort keys already made, for one language: a sort asks for each title's
/// many times.
final _keys = <String, String>{};
String? _keysFor;

String _buildKey(String text, String lang) {
  final nordic = _nordic[lang];
  final alias = _nordicAlias[lang] ?? const {};
  final out = StringBuffer();
  for (final r in text.trimLeft().toLowerCase().runes) {
    if (_isMark(r)) continue;
    var ch = String.fromCharCode(r);
    ch = alias[ch] ?? ch;
    if (nordic != null && nordic.contains(ch)) {
      out.writeCharCode(_afterZ + nordic.indexOf(ch));
      continue;
    }
    if (_expand[ch] case final e?) {
      out.write(e);
      continue;
    }
    ch = _fold[ch] ?? ch;
    final c = ch.runes.first;
    final cyr = _cyrillic.indexOf(ch);
    if (cyr >= 0) {
      out.writeCharCode(_cyrillicBase + cyr);
    } else if (c >= 0x30A1 && c <= 0x30F6) {
      out.writeCharCode(c - 0x60); // katakana as hiragana
    } else {
      out.writeCharCode(c);
    }
  }
  return out.toString();
}

/// Kana rows by their first hiragana, and where each row starts.
const _kanaRows = 'あかさたなはまやらわ';
const _kanaStarts = [
  0x3041,
  0x304B,
  0x3055,
  0x305F,
  0x306A,
  0x306F,
  0x307E,
  0x3083,
  0x3089,
  0x308E,
];

/// Hangul's first consonants (doubled ones file with the single).
const _hangulInitials = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _hangulRail = 'ㄱㄴㄷㄹㅁㅂㅅㅇㅈㅊㅋㅌㅍㅎ';
const _hangulSingle = {'ㄲ': 'ㄱ', 'ㄸ': 'ㄷ', 'ㅃ': 'ㅂ', 'ㅆ': 'ㅅ', 'ㅉ': 'ㅈ'};

bool _isHan(int c) =>
    (c >= 0x4E00 && c <= 0x9FFF) ||
    (c >= 0x3400 && c <= 0x4DBF) ||
    (c >= 0xF900 && c <= 0xFAFF);

/// The rail's one letter for Chinese characters.
String get _hanLetter => _lang == 'zh' ? '汉' : '漢';

/// The index letter [text] files under: its first letter (accents set
/// aside) in its script's form, or `#` for anything else.
String indexLetter(String text) {
  final key = sortKey(text);
  if (key.isEmpty) return '#';
  final c = key.runes.first;
  if (c >= 0x61 && c <= 0x7A) return String.fromCharCode(c - 0x20);
  final nordic = _nordic[_lang];
  if (nordic != null && c >= _afterZ && c < _afterZ + nordic.length) {
    return nordic[c - _afterZ].toUpperCase();
  }
  if (c >= _cyrillicBase && c < _cyrillicBase + _cyrillic.length) {
    return _cyrillic[c - _cyrillicBase].toUpperCase();
  }
  if (c >= 0x03B1 && c <= 0x03C9) return String.fromCharCode(c).toUpperCase();
  if (c >= 0x05D0 && c <= 0x05EA) return String.fromCharCode(c);
  if (c >= 0x0621 && c <= 0x064A) return String.fromCharCode(c);
  if (c >= 0x3041 && c <= 0x3096) {
    var row = 0;
    while (row + 1 < _kanaStarts.length && c >= _kanaStarts[row + 1]) {
      row++;
    }
    return _kanaRows[row];
  }
  if (c >= 0xAC00 && c <= 0xD7A3) {
    final initial = _hangulInitials[(c - 0xAC00) ~/ 588];
    return _hangulSingle[initial] ?? initial;
  }
  if (c >= 0x3131 && c <= 0x314E) {
    final ch = String.fromCharCode(c);
    final single = _hangulSingle[ch] ?? ch;
    if (_hangulRail.contains(single)) return single;
  }
  if (_isHan(c)) return _hanLetter;
  return '#';
}

enum _Script { latin, greek, cyrillic, hebrew, arabic, kana, hangul, han }

/// Each language's own alphabet on the rail, shown in full.
const _alphabets = {
  'ru': 'АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ',
  'uk': 'АБВГҐДЕЄЖЗИІЇЙКЛМНОПРСТУФХЦЧШЩЬЮЯ',
  'el': 'ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩ',
  'he': 'אבגדהוזחטיכלמנסעפצקרשת',
  'ar': 'ابتثجحخدذرزسشصضطظعغفقكلمنهوي',
  'ja': '$_kanaRows漢',
  'ko': _hangulRail,
};

const _nativeScript = {
  'ru': _Script.cyrillic,
  'uk': _Script.cyrillic,
  'el': _Script.greek,
  'he': _Script.hebrew,
  'ar': _Script.arabic,
  'ja': _Script.kana,
  'ko': _Script.hangul,
  'zh': _Script.han,
};

/// [letter]'s script, and its place within it.
(_Script, int)? _place(String letter) {
  final c = letter.runes.first;
  if (c >= 0x41 && c <= 0x5A) return (_Script.latin, c - 0x41);
  final nordic = _nordic[_lang]?.toUpperCase();
  if (nordic != null && nordic.contains(letter)) {
    return (_Script.latin, 26 + nordic.indexOf(letter));
  }
  final cyr = _cyrillic.indexOf(letter.toLowerCase());
  if (cyr >= 0) return (_Script.cyrillic, cyr);
  if (c >= 0x0391 && c <= 0x03A9) return (_Script.greek, c - 0x0391);
  if (c >= 0x05D0 && c <= 0x05EA) return (_Script.hebrew, c - 0x05D0);
  if (c >= 0x0621 && c <= 0x064A) return (_Script.arabic, c - 0x0621);
  final row = _kanaRows.indexOf(letter);
  if (row >= 0) return (_Script.kana, row);
  final hangul = _hangulRail.indexOf(letter);
  if (hangul >= 0) return (_Script.hangul, hangul);
  if (letter == '漢' || letter == '汉') return (_Script.han, 0);
  return null;
}

/// Where rail [letter] comes in the list: `#` first, then the app
/// language's script, then Latin, then the other scripts.
int letterOrder(String letter) {
  if (letter == '#' || letter.isEmpty) return 0;
  final lang = _lang;
  if (lang != _ordersFor) {
    _orders.clear();
    _ordersFor = lang;
    final native = _nativeScript[lang] ?? _Script.latin;
    final scripts = [
      native,
      for (final s in _Script.values)
        if (s != native) s,
    ];
    _scriptRank = [for (final s in _Script.values) scripts.indexOf(s)];
  }
  if (_orders[letter] case final o?) return o;
  final p = _place(letter);
  final order = p == null ? 0 : 1 + _scriptRank[p.$1.index] * 1000 + p.$2;
  if (_orders.length > 5000) _orders.clear();
  return _orders[letter] = order;
}

/// [letterOrder]s already worked out, and each script's rank, for one
/// language: a sort asks for them on every comparison.
final _orders = <String, int>{};
String? _ordersFor;
List<int> _scriptRank = const [];

/// The rail's letters for a list whose sections file under [present]:
/// `#`, the app language's alphabet, A–Z, and any other script's letters
/// the list has, in list order.
List<String> railLetters(Iterable<String> present) {
  final nordic = _nordic[_lang]?.toUpperCase() ?? '';
  final letters = {
    '#',
    for (var c = 0x41; c <= 0x5A; c++) String.fromCharCode(c),
    ...nordic.split(''),
    ...(_alphabets[_lang] ?? (_lang == 'zh' ? _hanLetter : '')).split(''),
    ...present,
  }..removeWhere((l) => l.isEmpty);
  return letters.toList()..sort((a, b) => letterOrder(a) - letterOrder(b));
}

/// Index order: by [indexLetter] (so `#` comes first), then by [sortKey].
int compareIndexed(String a, String b) {
  final byLetter = letterOrder(indexLetter(a)) - letterOrder(indexLetter(b));
  return byLetter != 0 ? byLetter : sortKey(a).compareTo(sortKey(b));
}
