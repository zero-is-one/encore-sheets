import 'dart:convert';
import 'dart:isolate';

import 'package:crisp_notation_core/crisp_notation_core.dart';
import 'package:flutter/services.dart';

/// One tune of an ABC file, engraved.
class AbcTune {
  const AbcTune({
    required this.text,
    required this.pdf,
    this.title = '',
    this.composer = '',
  });

  /// The tune's ABC as read: the file header, then its `X:` block.
  final String text;
  final Uint8List pdf;

  /// From `T:` and `C:` ('' : none).
  final String title;
  final String composer;
}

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

/// Engraves every tune in [abc], one PDF each, on A4 pages, off the UI
/// thread. Tunes that can't be read (no `K:` line, nothing to print) are
/// left out; none at all throws [FormatException].
Future<List<AbcTune>> engraveAbc(String abc) async {
  final font = await rootBundle.load(_musicFont);
  final metadata = await rootBundle.loadString(_fontMetadata);
  final bytes = font.buffer.asUint8List(font.offsetInBytes, font.lengthInBytes);
  return Isolate.run(() => engraveAbcWith(abc, bytes, metadata));
}

const _musicFont = 'assets/fonts/bravura/Bravura.otf';
const _fontMetadata = 'assets/fonts/bravura/bravura_metadata.json';

/// [engraveAbc] with the music font and its SMuFL metadata JSON given.
List<AbcTune> engraveAbcWith(
  String abc,
  Uint8List musicFont,
  String fontMetadata,
) {
  final settings = LayoutSettings(
    metadata: SmuflMetadata.fromJson(
      jsonDecode(fontMetadata) as Map<String, Object?>,
    ),
    // The PDF prints text in the standard Times faces: space for them.
    textWidth: timesTextWidth,
  );
  final tunes = <AbcTune>[];
  for (final text in splitAbcTunes(abc)) {
    final tune = _engrave(text, settings, musicFont);
    if (tune != null) tunes.add(tune);
  }
  if (tunes.isEmpty) throw const FormatException('no ABC tune');
  return tunes;
}

/// [system] with each staff named from its `V:` line's `name=` (or `nm=`),
/// which prints beside the first system. Left as it is unless the voices
/// line up one to one with the staves.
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
  );
}

/// A staff space of 1.75 mm (rastral size 3): easy to read on a stand.
const _spatium = Spatium(1.75);

AbcTune? _engrave(String text, LayoutSettings settings, Uint8List font) {
  final StaffSystem system;
  try {
    system = staffSystemFromAbc(text);
  } on FormatException {
    return null;
  }
  final hasNotes = system.staves.any(
    (p) => p.measures.any((m) => m.elements.isNotEmpty),
  );
  if (!hasNotes) return null;
  final meta = system.staves.first.metadata;
  final score = MultiPartScore.fromStaffSystem(_named(system, text));
  final heading = ScoreMetadata(
    title: meta.title,
    subtitle: meta.subtitle,
    composer: meta.composer,
    lyricist: meta.lyricist,
  );
  final metrics = pageMetricsFor(PaperSize.a4, _spatium);
  final paged = layoutMultiPartPages(
    score,
    settings,
    metrics: metrics,
    firstPageTop: titleBlockHeight(heading),
    // Tunes are short: keep systems together at the top, not spread down
    // the page.
    justifyVertically: false,
  );
  final pdf = multiPartPagesToPdf(
    paged,
    musicFont: font,
    pointsPerSpace: _spatium.millimetres * 72 / 25.4,
    metadata: heading,
  );
  return AbcTune(
    text: text,
    pdf: pdf,
    title: meta.title?.trim() ?? '',
    composer: meta.composer?.trim() ?? '',
  );
}
