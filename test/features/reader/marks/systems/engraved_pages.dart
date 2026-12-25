import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crisp_notation_core/crisp_notation_core.dart';
import 'package:encore_sheets/features/reader/marks/systems/page_ink.dart';
import 'package:pdfrx/pdfrx.dart';

/// What a made-up score is like.
typedef ScoreKind = ({
  int staves,

  /// Verses of lyrics under the first staff.
  int verses,

  /// How far notes stray from the staff's middle, in steps.
  int reach,

  /// Staff spaces between systems, and between the staves of one.
  double systemGap,
  double staffGap,

  /// A staff space, in millimetres.
  double space,
  int seed,
});

/// A page of a made-up score, and where its systems are: the top line of
/// each one's first staff and the bottom line of its last (page fractions).
typedef EngravedPage = ({
  PageGrey grey,
  List<({double top, double bottom})> rows,
});

/// [kind]'s MusicXML: random notes, slurs and lyrics in 4/4.
String musicXmlOf(ScoreKind kind, {int measures = 40}) {
  final random = Random(kind.seed);
  final out = StringBuffer('<score-partwise version="4.0"><part-list>');
  for (var p = 1; p <= kind.staves; p++) {
    out.write('<score-part id="P$p"><part-name/></score-part>');
  }
  out.write('</part-list>');
  for (var p = 1; p <= kind.staves; p++) {
    final bass = p > 1 && p == kind.staves;
    out.write('<part id="P$p">');
    for (var m = 1; m <= measures; m++) {
      out.write('<measure number="$m">');
      if (m == 1) {
        out.write(
          '<attributes><divisions>2</divisions>'
          '<key><fifths>${random.nextInt(9) - 4}</fifths></key>'
          '<time><beats>4</beats><beat-type>4</beat-type></time>'
          '<clef><sign>${bass ? 'F' : 'G'}</sign>'
          '<line>${bass ? 4 : 2}</line></clef></attributes>',
        );
      }
      final eighths = random.nextInt(3) == 0;
      final slur = random.nextInt(3) == 0;
      final n = eighths ? 8 : 4;
      for (var i = 0; i < n; i++) {
        // B4 is the middle line of a treble staff, D3 of a bass one.
        final step =
            (bass ? 22 : 34) + random.nextInt(2 * kind.reach + 1) - kind.reach;
        out.write(
          '<note><pitch><step>${'CDEFGAB'[step % 7]}</step>'
          '<octave>${step ~/ 7}</octave></pitch>'
          '<duration>${eighths ? 1 : 2}</duration>'
          '<type>${eighths ? 'eighth' : 'quarter'}</type>',
        );
        if (slur && (i == 0 || i == n - 1)) {
          out.write(
            '<notations><slur type="${i == 0 ? 'start' : 'stop'}" '
            'number="1"/></notations>',
          );
        }
        for (var v = 1; p == 1 && v <= kind.verses; v++) {
          out.write('<lyric number="$v"><text>la</text></lyric>');
        }
        out.write('</note>');
      }
      out.write('</measure>');
    }
    out.write('</part>');
  }
  return '$out</score-partwise>';
}

final _settings = LayoutSettings(
  metadata: SmuflMetadata.fromJson(
    jsonDecode(
      File('assets/fonts/bravura/bravura_metadata.json').readAsStringSync(),
    ) as Map<String, Object?>,
  ),
);
final _font = File('assets/fonts/bravura/Bravura.otf').readAsBytesSync();

/// [kind]'s pages, engraved by the app's own engraver and drawn as
/// `detectSystems` draws them.
Future<List<EngravedPage>> engravedPages(ScoreKind kind) async {
  final paged = layoutMultiPartPages(
    multiPartScoreFromMusicXml(musicXmlOf(kind)),
    _settings,
    metrics: pageMetricsFor(PaperSize.a4, Spatium(kind.space)),
    systemGap: kind.systemGap,
    staffGap: kind.staffGap,
    justifyVertically: false,
  );
  final doc = await PdfDocument.openData(
    multiPartPagesToPdf(
      paged,
      musicFont: _font,
      pointsPerSpace: kind.space * 72 / 25.4,
    ),
  );
  try {
    return [
      for (final (i, page) in paged.pages.indexed)
        (
          grey: await greyPage(doc.pages[i]),
          rows: [
            for (final s in page.systems)
              () {
                final layout = s.system.layout;
                final y = paged.metrics.marginTop + s.top - layout.top;
                return (
                  top: (y + layout.staffTop(0)) / paged.metrics.height,
                  bottom:
                      (y + layout.staffTop(kind.staves - 1) + 4) /
                      paged.metrics.height,
                );
              }(),
          ],
        ),
    ];
  } finally {
    await doc.dispose();
  }
}

/// [page] drawn 1000 across.
Future<PageGrey> greyPage(PdfPage page) async {
  final img = (await page.render(
    fullWidth: 1000,
    fullHeight: (1000 * page.height / page.width).roundToDouble(),
    backgroundColor: 0xFFFFFFFF,
  ))!;
  try {
    return PageGrey.ofBgra(img.width, img.height, img.pixels);
  } finally {
    img.dispose();
  }
}
