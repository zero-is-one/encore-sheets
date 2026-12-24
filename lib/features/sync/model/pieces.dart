import '../../../core/values/value_match.dart';
import 'canonical.dart';
import 'snapshot.dart';
import 'sync_plan.dart' show GroupKind;

/// Parts of a library settled piece by piece, so changes to different
/// pieces on two sides are all kept: a fingerprint by name for each. One
/// that isn't there is empty. They're remembered beside the whole
/// (`<whole>/<piece>`), with [piecesKnown] among them.
typedef Pieces = Map<String, String>;

/// Remembered with the pieces: those that aren't there were empty.
const piecesKnown = '';

/// What a piece is remembered as when it isn't known.
const pieceUnknown = '?';

/// The fingerprint of a piece that is [v].
String pieceKey(Object? v) => shortKey(contentKey(v));

/// What a piece was after the last sync ('' : empty); null when that isn't
/// known.
typedef PieceWas = String? Function(String piece);

/// Whether [a] and [b] have the same pieces.
bool samePieces(Pieces a, Pieces b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// Whether the pieces [now] of [whole] (with fingerprint [key]) are as they
/// were after the last sync, by what's remembered ([old]).
bool piecesUntouched(
  Map<String, String?>? old,
  String whole,
  String key,
  Pieces now,
) {
  final was = _known(old, whole, (key, now), (key, now));
  return was != null &&
      {...was.keys, ...now.keys}.every((n) => (was[n] ?? '') == (now[n] ?? ''));
}

/// The categories in library data [d], as they're written.
List<Map<String, Object?>> categoriesIn(Map<String, Object?> d) => [
  for (final c in (d['categories'] as List?) ?? const [])
    (c as Map).cast<String, Object?>(),
];

/// The values of category [c].
List<String> valuesOf(Map<String, Object?> c) => [
  ...?(c['values'] as List?)?.cast<String>(),
];

/// The pieces of library [g]: its name, each category and each value in
/// it, and their order.
Pieces libraryPieces(SideGroup g) {
  final cats = categoriesIn(g.data);
  final name = '${g.data['name'] ?? ''}';
  return {
    piecesKnown: '',
    if (name.isNotEmpty) 'name': pieceKey(name),
    if (cats.isNotEmpty)
      'order': pieceKey([
        for (final c in cats) [c['uid'], valuesOf(c).map(foldValue).toList()],
      ]),
    for (final c in cats) ...categoryPieces(c),
  };
}

/// The pieces of category [c]: itself and its values.
Pieces categoryPieces(Map<String, Object?> c) => {
  'category/${c['uid']}': pieceKey({...c}..remove('values')),
  for (final v in valuesOf(c)) valuePiece(c, v): pieceKey(v),
};

/// The name of [value]'s piece in category [c].
String valuePiece(Map<String, Object?> c, String value) =>
    'value/${c['uid']}/${foldValue(value)}';

/// Where a setlist is: these fields of it.
const setlistPlace = {'folder', 'library'};

/// The pieces of a setlist's notes: its own, those of its empty slots
/// whatever their order, and in order.
const setlistNotes = {'text', 'slots', 'slotOrder'};

/// The pieces of setlist [g]: where it is, its notes ([setlistNotes], always
/// there, and together, as older versions of the app know them), and the
/// rest (its name and running order).
Pieces setlistPieces(SideGroup g) {
  final text = g.data['notes'] ?? '';
  final slots = [
    for (final e in g.entries)
      if (e['u'] == null) '${e['n'] ?? ''}',
  ];
  final notes = [text, ...slots];
  return {
    piecesKnown: '',
    'place': pieceKey([for (final k in setlistPlace) g.data[k] ?? '']),
    if (notes.any((n) => n != '')) 'notes': pieceKey(notes),
    'text': pieceKey(text),
    'slots': pieceKey([...slots]..sort()),
    'slotOrder': pieceKey(slots),
    'list': pieceKey({
      for (final e in g.data.entries)
        if (!setlistPlace.contains(e.key) && e.key != 'notes') e.key: e.value,
      'entries': [for (final e in g.entries) e['u']],
    }),
  };
}

/// Where the pieces of a library's setlist folders for a folder start.
const folderPiece = 'k:';

/// The pieces of a library's setlist [folders]: each folder, and the place
/// of each folder and setlist.
Pieces folderPieces(Object? folders) => {
  if (folders is Map) ...{
    for (final path in (folders['kept'] as List?) ?? const [])
      '$folderPiece$path': pieceKey(path),
    for (final e in ((folders['places'] as Map?) ?? const {}).entries)
      'p:${e.key}': pieceKey((e.value as num).toDouble()),
  },
};

/// The fingerprint of a library's setlist [folders], whenever they were
/// arranged; '' without any.
String foldersKeyOf(Object? folders) {
  final pieces = folderPieces(folders);
  return pieces.isEmpty ? '' : pieceKey(pieces);
}

/// What the pieces of [whole] were, by what's remembered ([old]). When only
/// the whole is (by an older version of the app), it's what the side that
/// still has it has: [a] or [b], each with the whole's fingerprint.
PieceWas piecesWere(
  Map<String, String?>? old,
  String whole,
  (String, Pieces) a,
  (String, Pieces) b,
) {
  final known = _known(old, whole, a, b);
  if (known == null) return (_) => null;
  return (piece) => switch (known[piece]) {
    pieceUnknown => null,
    final v => v ?? '',
  };
}

Map<String, String?>? _known(
  Map<String, String?>? old,
  String whole,
  (String, Pieces) a,
  (String, Pieces) b,
) {
  if (old == null) return null;
  final prefix = '$whole/';
  if (old.containsKey('$prefix$piecesKnown')) {
    return _withSetlistNotes(whole, _piecesIn(old, prefix), [a.$2, b.$2]);
  }
  return switch (old[whole]) {
    null => null,
    final w when w == a.$1 => a.$2,
    final w when w == b.$1 => b.$2,
    _ => null,
  };
}

/// [pieces] of [whole] as an older version of the app says them, with the
/// [setlistNotes] that it doesn't know: from the first of [sides] that has
/// the same notes, or unknown.
Map<String, String?> _withSetlistNotes(
  String whole,
  Map<String, String?> pieces,
  List<Map<String, String?>> sides,
) => {
  if (whole.startsWith('${GroupKind.setlist.name}/'))
    for (final n in setlistNotes)
      n:
          sides
              .where((s) => s[n] != null && s['notes'] == pieces['notes'])
              .firstOrNull?[n] ??
          pieceUnknown,
  ...pieces,
};

/// What the pieces of a piece were ('' : empty), by what's remembered
/// ([old]). They're kept as [group], apart from the other pieces, with the
/// fingerprint of the [whole] they're of: an older version of the app, which
/// doesn't know them, may have remembered another since. Then they're those
/// of the side that still has the [whole] (null: not known), [a] or [b].
PieceWas partsWere(
  Map<String, String?>? old,
  String group,
  String? whole,
  (String, Pieces) a,
  (String, Pieces) b,
) {
  final Map<String, String?> known;
  if (whole == null) {
    return (_) => null;
  } else if (whole.isEmpty) {
    known = const {};
  } else if (old?['$group/'] == whole) {
    known = _piecesIn(old!, '$group/');
  } else if (whole == a.$1) {
    known = a.$2;
  } else if (whole == b.$1) {
    known = b.$2;
  } else {
    return (_) => null;
  }
  return (piece) => known[piece] ?? '';
}

/// The pieces [parts] of [whole], as [partsWere] finds them in [group].
Pieces partsOf(String group, String whole, Pieces parts) => {
  if (whole.isNotEmpty) ...{
    '$group/': whole,
    for (final e in parts.entries) '$group/${e.key}': e.value,
  },
};

/// What to remember as [group]: the pieces of [whole], from the first of
/// [known] that has them.
Map<String, String?> rememberedParts(
  String group,
  String? whole,
  List<Map<String, String?>?> known,
) {
  if (whole == null || whole.isEmpty) return const {};
  final from = known.where((m) => m?['$group/'] == whole).firstOrNull;
  return {
    for (final e in (from ?? const <String, String?>{}).entries)
      if (e.key.startsWith('$group/')) e.key: e.value,
  };
}

Map<String, String?> _piecesIn(Map<String, String?> m, String prefix) => {
  for (final e in m.entries)
    if (e.key.startsWith(prefix)) e.key.substring(prefix.length): e.value,
};

/// The pieces of [whole] to remember, by name: what both sides ([a], [b])
/// have, and where they differ what was remembered ([old]), or that it
/// isn't known. Empty when a side doesn't say what its pieces are, and for
/// a library that was left out of its first sync: its categories can still
/// be found to be the same.
Map<String, String> rememberedPieces(
  String whole, {
  required Map<String, String?>? old,
  required Map<String, String?> a,
  required Map<String, String?> b,
}) {
  final prefix = '$whole/';
  final marker = '$prefix$piecesKnown';
  final alike = a[whole] != null && a[whole] == b[whole];
  var pa = _piecesIn(a.containsKey(marker) || !alike ? a : b, prefix);
  var pb = _piecesIn(b.containsKey(marker) || !alike ? b : a, prefix);
  if (!pa.containsKey(piecesKnown) || !pb.containsKey(piecesKnown)) {
    // Said by an older version of the app.
    return {
      for (final e in _piecesIn(old ?? const {}, prefix).entries)
        '$prefix${e.key}': e.value ?? pieceUnknown,
    };
  }
  (pa, pb) = (
    _withSetlistNotes(whole, pa, [pb]),
    _withSetlistNotes(whole, pb, [pa]),
  );
  final known = _known(
    old,
    whole,
    (a[whole] ?? '', pa.cast()),
    (b[whole] ?? '', pb.cast()),
  );
  if (known == null &&
      whole.startsWith('${GroupKind.library.name}/') &&
      !samePieces(pa.cast(), pb.cast())) {
    return const {};
  }
  final out = <String, String>{};
  for (final name in {...pa.keys, ...pb.keys, ...?known?.keys}) {
    final now = pa[name] ?? '';
    final value = now == (pb[name] ?? '')
        ? now
        : known == null
        ? pieceUnknown
        : known[name] ?? '';
    if (value.isNotEmpty || name == piecesKnown) out['$prefix$name'] = value;
  }
  return out;
}
