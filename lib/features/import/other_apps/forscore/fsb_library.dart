import 'unicode_compose.dart';

/// What a forScore backup's library list (its first record, a property
/// list) says about the scores: their details, bookmarks, audio, the
/// libraries they're in, and the setlists. Only what Encore can use is
/// kept. File names are composed ([composeUnicode]): forScore stores them
/// decomposed.
class FsLibrary {
  FsLibrary({this.scores = const {}, this.setlists = const []});

  /// By file name.
  final Map<String, FsScore> scores;
  final List<FsSetlist> setlists;

  /// Pages with drawings or text on them, by file name: Encore can't bring
  /// those in yet.
  final markedPages = <String, Set<int>>{};
}

/// A key: its tonic as written ("F♯") and whether it's minor.
typedef FsKey = ({String note, bool minor});

class FsScore {
  FsScore(this.file);

  final String file;
  var title = '';
  var composer = '';
  var genre = '';
  FsKey? key;

  /// Comma-separated, as forScore keeps them.
  var keywords = '';
  var labels = <String>[];

  /// forScore libraries the score is in.
  var libraries = <String>[];

  /// 0–5 stars, 0–5 difficulty (0: not set).
  var rating = 0;
  var difficulty = 0;
  int? bpm;
  var signature = '';
  var bookmarks = <FsBookmark>[];

  /// Audio file names, in order.
  var tracks = <String>[];
}

/// A bookmark: a page ([first] == [last]) or a range of pages, 0-based
/// and inclusive, with its own details.
class FsBookmark {
  FsBookmark({
    required this.title,
    required this.first,
    required this.last,
    this.composer = '',
    this.genre = '',
    this.key,
    this.keywords = '',
    this.bpm,
    this.signature = '',
  });

  final String title;
  final int first;
  final int last;
  final String composer;
  final String genre;
  final FsKey? key;
  final String keywords;
  final int? bpm;
  final String signature;

  bool get isRange => last > first;
}

class FsSetlist {
  const FsSetlist(this.name, this.entries);

  final String name;
  final List<FsEntry> entries;
}

/// One setlist entry: a score's file, and for a bookmark its title and
/// first page (0-based).
typedef FsEntry = ({String file, String title, int? first});

const _set = '&SET;';

/// Reads [plist], the backup's library list.
FsLibrary readFsLibrary(Map<String, Object?> plist) {
  final scores = <String, FsScore>{};
  final lib = FsLibrary(scores: scores, setlists: _setlists(plist));
  FsScore score(String file) => scores.putIfAbsent(file, () => FsScore(file));
  final page = RegExp(r'^(.*)\|(\d+)\|([^|]+)$');
  for (final MapEntry(:key, :value) in plist.entries) {
    if (key.startsWith('&') || key.endsWith('.plist')) continue;
    if (key.contains('&BLU;')) {
      final file = composeUnicode(key.split('&BLU;').first);
      final p = int.tryParse(key.split('&BLU;')[1]) ?? 0;
      lib.markedPages.putIfAbsent(file, () => {}).add(p);
      continue;
    }
    if (page.firstMatch(key) case final m?) {
      if (m.group(3) == 'textAnnotations' &&
          value is List &&
          value.isNotEmpty) {
        lib.markedPages
            .putIfAbsent(composeUnicode(m.group(1)!), () => {})
            .add(int.parse(m.group(2)!));
      }
      continue;
    }
    final bar = key.lastIndexOf('|');
    if (bar <= 0 || bar == key.length - 1) continue;
    final file = composeUnicode(key.substring(0, bar));
    final s = score(file);
    switch (key.substring(bar + 1)) {
      case 'title':
        s.title = _text(value);
      case 'composer':
        s.composer = _text(value);
      case 'genre':
        s.genre = _text(value);
      case 'key':
        s.key = fsKey(value);
      case 'keywords':
        s.keywords = _list(value).join(', ');
      case 'labels':
        s.labels = _list(value);
      case 'libraries':
        s.libraries = _list(value);
      case 'rating':
        s.rating = (_int(value) ?? 0).clamp(0, 5);
      case 'difficulty':
        // forScore's 1–3 spread over 1–5: 1, 3, 5.
        final d = (_int(value) ?? 0).clamp(0, 3);
        s.difficulty = d == 0 ? 0 : d * 2 - 1;
      case 'bpm':
        s.bpm = _bpm(value);
      case 'signature':
        s.signature = _text(value);
      case 'bookmarks':
        s.bookmarks = _bookmarks(value);
      case 'Tracks' || 'tracks':
        s.tracks = _tracks(value);
    }
  }
  return lib;
}

/// forScore's key code: hundreds = the letter (C = 1 … B = 7), tens = the
/// accidental (♭ 0, ♮ 1, ♯ 2), units = the mode (major 0, minor 1); 611
/// is A minor. Null for anything else.
FsKey? fsKey(Object? value) {
  final code = _int(value);
  if (code == null || code < 100 || code > 799) return null;
  final letter = code ~/ 100;
  final accidental = code ~/ 10 % 10;
  final mode = code % 10;
  if (accidental > 2 || mode > 1) return null;
  final note = 'CDEFGAB'[letter - 1] + const ['♭', '', '♯'][accidental];
  return (note: note, minor: mode == 1);
}

List<FsSetlist> _setlists(Map<String, Object?> plist) {
  final listed = plist['&SYS;setlists'];
  final order = <String>{
    for (final k in listed is List ? listed : const [])
      if (k is String && k.startsWith(_set) && plist.containsKey(k)) k,
  }.toList();
  // Setlists missing from the order come after, by name.
  final rest = [
    for (final k in plist.keys)
      if (k.startsWith(_set) && !order.contains(k)) k,
  ]..sort();
  return [
    for (final k in [...order, ...rest])
      if (plist[k] case final List<Object?> entries)
        FsSetlist(composeUnicode(k.substring(_set.length)), [
          for (final e in entries) ?_entry(e),
        ]),
  ];
}

FsEntry? _entry(Object? e) {
  if (e is String && e.isNotEmpty) {
    return (file: composeUnicode(e), title: '', first: null);
  }
  if (e is! Map) return null;
  final file = _text(e['FilePath']);
  if (file.isEmpty) return null;
  final first = _int(e['First Page']);
  return (
    file: composeUnicode(file),
    title: composeUnicode(_text(e['Title'])),
    first: first != null && first > 0 ? first - 1 : null,
  );
}

List<FsBookmark> _bookmarks(Object? value) {
  final seen = <String>{};
  final out = <FsBookmark>[];
  for (final b in value is List ? value : const []) {
    if (b is! Map) continue;
    final first = _int(b['First Page']);
    if (first == null || first < 1) continue;
    final last = _int(b['Last Page']) ?? 0;
    final title = composeUnicode(_text(b['Title']));
    final end = last < first ? first : last;
    // iCloud sync can copy a bookmark many times over.
    if (!seen.add('$first-$end-$title')) continue;
    out.add(
      FsBookmark(
        title: title,
        first: first - 1,
        last: end - 1,
        composer: _text(b['Composer']),
        genre: _text(b['Genre']),
        key: fsKey(b['Key']),
        keywords: _list(b['Keyword'] ?? b['Keywords']).join(', '),
        bpm: _bpm(b['BPM']),
        signature: _text(b['Signature']),
      ),
    );
  }
  out.sort((a, b) => a.first.compareTo(b.first));
  return out;
}

List<String> _tracks(Object? value) => [
  for (final t in value is List ? value : [value])
    if (t is Map && _text(t['Song Title']).isNotEmpty)
      composeUnicode(_text(t['Song Title'])),
];

String _text(Object? v) => switch (v) {
  final String s => composeUnicode(s.trim()),
  final num n => '$n',
  _ => '',
};

/// A list from an array or a comma-separated string, trimmed.
List<String> _list(Object? v) => [
  for (final item in v is List ? v : [v])
    for (final part in _text(item).split(','))
      if (part.trim().isNotEmpty) part.trim(),
];

int? _int(Object? v) => switch (v) {
  final int i => i,
  final double d when d.isFinite => d.round(),
  final String s => int.tryParse(s.trim()),
  _ => null,
};

int? _bpm(Object? v) {
  final n = _int(v);
  return n == null || n <= 0 ? null : n;
}
