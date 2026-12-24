import '../../reader/practice/practice_tools.dart'
    show Metronome, PracticeTools;
import '../../reader/practice/tuning.dart';
import 'canonical.dart';
import 'pieces.dart';

/// The metronome of a score that has none saved.
final Map<String, Object?> _metronome = () {
  final m = Metronome();
  final json = m.toJson();
  m.dispose();
  return json;
}();

/// Practice settings [doc] (the metronome and tuner) of a score in [key], as
/// compared: without those that are as they start out. A first save writes
/// them too, which says no more than having none.
Map<String, Object?> practiceView(Object? doc, Object? key) {
  if (doc is! Map) return const {};
  final tuner = {
    'reference': Tuning.standard,
    'note': PracticeTools.tonicOf('${key ?? ''}') ?? 9,
    'octave': 4,
  };
  return {
    for (final (name, start) in [('metronome', _metronome), ('tuner', tuner)])
      if (doc[name] case final own?)
        if (own is! Map)
          name: own
        else if ({...start, ...own.cast<String, Object?>()} case final whole
            when contentKey(whole) != contentKey(start))
          name: whole,
  };
}

/// Marks [doc] as compared: without the pages' zooms, which follow each
/// other device's edits but are none of their own, and without empty lists
/// (a first save writes them all).
Map<String, Object?> marksView(Object? doc) => {
  if (doc is Map)
    for (final MapEntry(:key, :value) in doc.entries)
      if (key != 'zooms' &&
          key != 'landscapeZooms' &&
          !(value is Iterable && value.isEmpty) &&
          !(value is Map && value.isEmpty))
        '$key': value,
};

/// The kind of mark (settled apart from the others) that [key] of a score's
/// marks is part of: what's cut out goes with what's pasted, say.
String markKind(String key) => switch (key) {
  'cuts' => 'pastes',
  'noStops' => 'splits',
  'angles' => 'crops',
  _ => key,
};

/// A piece for each kind of mark in details [data].
Pieces markPieces(Object? data) {
  final kinds = <String, Map<String, Object?>>{};
  for (final e in marksView(data is Map ? data['marks'] : null).entries) {
    (kinds[markKind(e.key)] ??= {})[e.key] = e.value;
  }
  return {for (final e in kinds.entries) e.key: pieceKey(e.value)};
}

/// The values a score with details [data] has, by category uid.
Map<String, Object?> categoryValuesIn(Object? data) => {
  if (data case {'categories': final Map<Object?, Object?> m})
    for (final MapEntry(:key, :value) in m.entries)
      if (value is List && value.isNotEmpty) '$key': value,
};

/// Where the pieces of details with values in a category start.
const categoryValuesPiece = 'values/';

/// The pieces of details [data]: the score's fields, its values in each
/// category, its marks, and its metronome and tuner.
Pieces detailsPieces(Object? data) {
  final d = data is Map ? data : const <Object?, Object?>{};
  final marks = marksView(d['marks']);
  final practice = practiceView(d['practice'], d['key']);
  final fields = {
    for (final e in d.entries)
      if (!const {'marks', 'practice', 'categories'}.contains(e.key))
        e.key: e.value,
  };
  return {
    piecesKnown: '',
    if (fields.isNotEmpty) 'fields': pieceKey(fields),
    if (marks.isNotEmpty) 'marks': pieceKey(marks),
    if (practice.isNotEmpty) 'practice': pieceKey(practice),
    for (final e in categoryValuesIn(d).entries)
      '$categoryValuesPiece${e.key}': pieceKey(e.value),
  };
}

/// Uids of the libraries a score with groups [data] is in.
Set<String> librariesIn(Object? data) => {
  if (data case {'libraries': final List<Object?> l}) ...l.cast<String>(),
};

/// A piece for each library a score is in.
Pieces scoreLibraryPieces(Object? data) => {
  piecesKnown: '',
  for (final uid in librariesIn(data)) uid: '1',
};
