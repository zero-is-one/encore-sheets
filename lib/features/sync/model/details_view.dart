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

/// The pieces of details [data]: the score's fields, its marks, and its
/// metronome and tuner.
Pieces detailsPieces(Object? data) {
  final d = data is Map ? data : const <Object?, Object?>{};
  final marks = marksView(d['marks']);
  final practice = practiceView(d['practice'], d['key']);
  final fields = {
    for (final e in d.entries)
      if (e.key != 'marks' && e.key != 'practice') e.key: e.value,
  };
  return {
    piecesKnown: '',
    if (fields.isNotEmpty) 'fields': pieceKey(fields),
    if (marks.isNotEmpty) 'marks': pieceKey(marks),
    if (practice.isNotEmpty) 'practice': pieceKey(practice),
  };
}
