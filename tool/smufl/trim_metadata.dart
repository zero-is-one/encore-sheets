// Writes assets/fonts/bravura/bravura_metadata.json: the parts of
// Bravura's SMuFL metadata the ABC engraver (crisp_notation_core) reads —
// numeric engraving defaults, glyph bounding boxes and stem anchors — so
// the app doesn't ship the whole 1.2 MB file.
//
//   fvm dart run tool/smufl/trim_metadata.dart <Bravura.json>
//
// Bravura.json: github.com/steinbergmedia/bravura (redist/Bravura.json),
// SIL OFL 1.1 like the font. Use the release matching Bravura.otf.
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: trim_metadata.dart <Bravura.json>');
    exit(64);
  }
  final meta = jsonDecode(File(args[0]).readAsStringSync()) as Map;
  final defaults = meta['engravingDefaults'] as Map;
  final boxes = meta['glyphBBoxes'] as Map;
  final anchors = meta['glyphsWithAnchors'] as Map;
  const stems = ['stemUpSE', 'stemDownNW'];
  final out = {
    'fontName': meta['fontName'],
    'fontVersion': meta['fontVersion'],
    'engravingDefaults': {
      for (final MapEntry(:key, :value) in defaults.entries)
        if (value is num) key: value,
    },
    'glyphBBoxes': {
      for (final MapEntry(:key, value: Map<Object?, Object?> value)
          in boxes.entries)
        key: {'bBoxNE': value['bBoxNE'], 'bBoxSW': value['bBoxSW']},
    },
    'glyphsWithAnchors': {
      for (final MapEntry(:key, value: Map<Object?, Object?> value)
          in anchors.entries)
        if (stems.any(value.containsKey))
          key: {
            for (final s in stems)
              if (value.containsKey(s)) s: value[s],
          },
    },
  };
  File('assets/fonts/bravura/bravura_metadata.json')
      .writeAsStringSync(jsonEncode(out));
}
