import 'package:crisp_notation_core/crisp_notation_core.dart';

/// [abc]'s tunes, each as text that reads on its own: the file header
/// (everything before the first `X:`, such as `%%` directives or shared
/// `M:`/`L:` defaults) followed by one `X:` block. A file without `X:` is
/// one tune.
List<String> splitAbcTunes(String abc) {
  final lines = abc.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  bool opensTune(String l) => l.trimLeft().startsWith('X:');
  final first = lines.indexWhere(opensTune);
  if (first < 0) return [abc];
  final header = lines.sublist(0, first);
  final tunes = <String>[];
  var start = first;
  for (var i = first + 1; i <= lines.length; i++) {
    if (i < lines.length && !opensTune(lines[i])) continue;
    tunes.add([...header, ...lines.sublist(start, i)].join('\n'));
    start = i;
  }
  return tunes;
}

/// ABC tune [text] as staves, one per voice, each named from its `V:`
/// line's `name=` (or `nm=`). Throws [FormatException] without a `K:`
/// line.
StaffSystem abcStaves(String text) {
  final tune = withoutAbcProse(text);
  return _named(staffSystemFromAbc(tune), tune);
}

final _abcField = RegExp(r'^\s*[A-Za-z]:');

/// Tune [text] without the free text after it. A blank line ends a tune,
/// and what comes before the next `X:` is text, whose letters would be
/// read as notes. Some files have blank lines inside a tune, though, so
/// what's still music after one stays, and so do fields (`w:`, `V:`),
/// which hold no notes.
String withoutAbcProse(String text) {
  final lines = text.split('\n');
  final key = lines.indexWhere((l) => l.trimLeft().startsWith('K:'));
  if (key < 0) return text;
  final kept = lines.sublist(0, key + 1);
  var ended = false, music = false;
  for (var i = key + 1; i < lines.length;) {
    if (lines[i].trim().isEmpty) {
      ended = true;
      kept.add(lines[i++]);
      continue;
    }
    var end = i;
    while (end < lines.length && lines[end].trim().isNotEmpty) {
      end++;
    }
    final block = lines.sublist(i, end);
    // Before any music, it needn't have a bar line.
    if (!ended || block.any((l) => _isAbcMusic(l, barred: music))) {
      kept.addAll(block);
      music =
          music ||
          block.any(
            (l) => !_abcField.hasMatch(l) && !l.trimLeft().startsWith('%'),
          );
    } else {
      kept.addAll(block.where(_abcField.hasMatch));
    }
    i = end;
  }
  // No music in a form known here: left for the reader to make sense of.
  return music ? kept.join('\n') : text;
}

/// Whether [line] can only be ABC music: notes or rests, with a bar line
/// when [barred], and none of the letters ABC has no use for, which hardly
/// any sentence does without.
bool _isAbcMusic(String line, {required bool barred}) {
  if (_abcField.hasMatch(line)) return false;
  // Chord names, decorations, inline fields and comments hold any letter.
  final bare = line
      .replaceAll(RegExp(r'"[^"]*"|![^!]*!|\[[A-Za-z]:[^\]]*\]'), ' ')
      .replaceFirst(RegExp('%.*'), '');
  return bare.contains(RegExp('[A-Ga-gxzXZ]')) &&
      (!barred || bare.contains('|')) &&
      !bare.contains(RegExp('[h-tw]'));
}

/// [system] with its staves named from the `V:` lines in [text], which
/// print beside the first system (crisp_notation_core leaves them out).
/// Left as it is unless the voices line up one to one with the staves.
StaffSystem _named(StaffSystem system, String text) {
  final ids = <String>[];
  final names = <String, String>{};
  final voice = RegExp(r'^(?:V:|\[V:)\s*([^\s\]]+)([^\]\n]*)', multiLine: true);
  final name = RegExp(r'\b(?:name|nm)\s*=\s*(?:"([^"]*)"|(\S+))');
  for (final m in voice.allMatches(text)) {
    final id = m[1]!;
    if (!ids.contains(id)) ids.add(id);
    if (name.firstMatch(m[2]!) case final n?) {
      names.putIfAbsent(id, () => (n[1] ?? n[2]!).trim());
    }
  }
  final staves = system.staves;
  if (names.isEmpty || ids.length != staves.length) return system;
  return StaffSystem(
    [
      for (final (i, s) in staves.indexed)
        if (names[ids[i]] case final n? when n.isNotEmpty)
          s.copyWith(metadata: s.metadata.copyWith(instrument: n))
        else
          s,
    ],
    brackets: system.brackets,
    connectBarlines: system.connectBarlines,
    barlineGroups: system.barlineGroups,
    systemBreaks: system.systemBreaks,
    partialStaves: system.partialStaves,
    crossStaffChords: system.crossStaffChords,
  );
}
