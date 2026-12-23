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

/// Details [data] of a score as compared.
Object? detailsView(Object? data) {
  if (data is! Map) return data;
  final practice = practiceView(data['practice'], data['key']);
  return {
    for (final e in data.entries)
      if (e.key != 'practice') e.key: e.value,
    if (practice.isNotEmpty) 'practice': practice,
  };
}
