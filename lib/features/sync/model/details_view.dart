import '../../reader/practice/practice_tools.dart'
    show Metronome, PracticeTools;
import '../../reader/practice/tuning.dart';
import 'canonical.dart';

/// The metronome of a score that has none saved.
final Map<String, Object?> _metronome = () {
  final m = Metronome();
  final json = m.toJson();
  m.dispose();
  return json;
}();

/// The tuner of a score in [key] as it starts out, in the standard tuning.
Map<String, Object?> startTuner(Object? key) => {
  'reference': Tuning.standard,
  'note': PracticeTools.tonicOf('${key ?? ''}') ?? 9,
  'octave': 4,
  'fifth': false,
};

/// Practice settings [doc] (the metronome and tuner) of a score in [key], as
/// compared: without those that are as they start out. A first save writes
/// them too, which says no more than having none.
Map<String, Object?> practiceView(Object? doc, Object? key) {
  if (doc is! Map) return const {};
  return {
    for (final (name, start) in [
      ('metronome', _metronome),
      ('tuner', startTuner(key)),
    ])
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

/// The values a score with details [data] has, by category uid.
Map<String, Object?> categoryValuesIn(Object? data) => {
  if (data case {'categories': final Map<Object?, Object?> m})
    for (final MapEntry(:key, :value) in m.entries)
      if (value is List && value.isNotEmpty) '$key': value,
};

/// Uids of the libraries a score with groups [data] is in.
Set<String> librariesIn(Object? data) => {
  if (data case {'libraries': final List<Object?> l}) ...l.cast<String>(),
};
