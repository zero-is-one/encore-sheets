import 'dart:convert';
import 'dart:isolate';

import 'package:crisp_notation_core/crisp_notation_core.dart';
import 'package:flutter/services.dart';

import '../../../../core/text_file.dart';
import '../import_units.dart';
import 'abc.dart';
import 'even_bars.dart';

/// A music notation file format the import engraves.
enum NotationFormat {
  /// ABC: a tune book, one score per `X:` tune.
  abc,

  /// MusicXML, plain (.musicxml, .xml) or compressed (.mxl).
  musicXml,

  /// MuseScore, plain (.mscx) or compressed (.mscz).
  museScore,

  /// LilyPond source (.ly).
  lilyPond;

  /// The format of a file named [name], from its extension.
  static NotationFormat? of(String name) => switch (extensionOf(name)) {
    'abc' => abc,
    'musicxml' || 'xml' || 'mxl' => musicXml,
    'mscx' || 'mscz' => museScore,
    'ly' => lilyPond,
    _ => null,
  };
}

/// One score engraved from a notation file.
class Engraved {
  const Engraved({
    required this.pdf,
    this.source,
    this.title = '',
    this.composer = '',
  });

  final Uint8List pdf;

  /// For one tune of an ABC book: its text (file header + `X:` block).
  final String? source;

  /// From the file ('' : none).
  final String title;
  final String composer;
}

/// What a notation file held: its [scores], and how many tunes of an ABC
/// book couldn't be read ([leftOut]).
typedef EngravedFile = ({List<Engraved> scores, int leftOut});

/// Engraves notation file [name] ([bytes]) on A4 pages, off the UI
/// thread: one score, or one per tune of an ABC book. Throws
/// [FormatException] when there's nothing to print.
Future<EngravedFile> engraveNotation(String name, Uint8List bytes) async {
  final format = NotationFormat.of(name);
  if (format == null) throw const FormatException('not a notation file');
  final font = await rootBundle.load(_musicFont);
  final metadata = await rootBundle.loadString(_fontMetadata);
  final music = font.buffer.asUint8List(font.offsetInBytes, font.lengthInBytes);
  return Isolate.run(() => engraveNotationWith(format, bytes, music, metadata));
}

const _musicFont = 'assets/fonts/bravura/Bravura.otf';
const _fontMetadata = 'assets/fonts/bravura/bravura_metadata.json';

/// [engraveNotation] with the music font and its SMuFL metadata JSON
/// given.
EngravedFile engraveNotationWith(
  NotationFormat format,
  Uint8List bytes,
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
  Engraved? engrave(MultiPartScore Function() read) {
    final MultiPartScore score;
    try {
      score = read();
    } on FormatException {
      return null;
    }
    return _engrave(score, settings, musicFont);
  }

  var leftOut = 0;
  // One tune that can't be read or drawn doesn't stop the rest.
  Engraved? engraveTune(String tune) {
    try {
      return _engrave(
        MultiPartScore.fromStaffSystem(abcStaves(tune)),
        settings,
        musicFont,
        source: tune,
      );
    } on Object {
      leftOut++;
      return null;
    }
  }

  final List<Engraved?> out;
  switch (format) {
    case NotationFormat.abc:
      out = [
        for (final tune in splitAbcTunes(decodeTextFile(bytes)))
          engraveTune(tune),
      ];
    case NotationFormat.musicXml:
      // Reads plain MusicXML too (UTF-8 or UTF-16), not only the zip.
      out = [
        engrave(() => multiPartScoreFromMusicXml(readMusicXmlFromMxl(bytes))),
      ];
    case NotationFormat.museScore:
      final zipped = bytes.length > 1 && bytes[0] == 0x50 && bytes[1] == 0x4B;
      out = [
        engrave(
          () => multiPartScoreFromMscx(
            zipped ? readMscxFromMscz(bytes) : decodeTextFile(bytes),
          ),
        ),
      ];
    case NotationFormat.lilyPond:
      out = [engrave(() => multiPartFromLilyPond(decodeTextFile(bytes)))];
  }
  final scores = out.nonNulls.toList();
  if (scores.isEmpty) throw const FormatException('no music to print');
  return (scores: scores, leftOut: leftOut);
}

/// [score] engraved, or null when it holds no notes or rests.
Engraved? _engrave(
  MultiPartScore score,
  LayoutSettings settings,
  Uint8List font, {
  String? source,
}) {
  final hasMusic = score.parts.any(
    (p) => p.measures.any((m) => m.elements.isNotEmpty),
  );
  if (!hasMusic) return null;
  final meta = score.parts.first.metadata;
  final heading = ScoreMetadata(
    title: meta.title,
    subtitle: meta.subtitle,
    composer: meta.composer,
    lyricist: meta.lyricist,
    arranger: meta.arranger,
    copyright: meta.copyright,
  );
  final spatium = _spatiumFor(score.parts.length);
  final paged = layoutMultiPartPages(
    withEvenBars(score),
    settings,
    metrics: pageMetricsFor(PaperSize.a4, spatium),
    firstPageTop: titleBlockHeight(heading),
    // Keep systems together at the top, not spread down the page: most
    // imports are a page or two.
    justifyVertically: false,
  );
  return Engraved(
    pdf: multiPartPagesToPdf(
      paged,
      musicFont: font,
      pointsPerSpace: spatium.millimetres * 72 / 25.4,
      metadata: heading,
    ),
    source: source,
    title: meta.title?.trim() ?? '',
    composer: meta.composer?.trim() ?? '',
  );
}

/// A staff space easy to read on a stand: 1.75 mm for a part or a piano
/// score, smaller as more staves share the page.
Spatium _spatiumFor(int staves) => switch (staves) {
  <= 2 => const Spatium(1.75),
  <= 5 => const Spatium(1.5),
  _ => const Spatium(1.2),
};
