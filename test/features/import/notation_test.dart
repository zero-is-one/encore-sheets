import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crisp_notation_core/crisp_notation_core.dart';
import 'package:encore_sheets/features/import/job/import_readers.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/import/job/notation/abc.dart';
import 'package:encore_sheets/features/import/job/notation/even_bars.dart';
import 'package:encore_sheets/features/import/job/notation/notation_pdf.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

const _book = '''
%abc-2.1
% A tune book: the header's defaults apply to every tune.
L:1/8

X:1
T:The Morning Walk
C:Trad.
M:6/8
K:D
|:"D"d2A F2A|"G"B2G "A"A3|{c}d2e f>ed|"A"e3- e3:|
|1 "D"d6:|2 "D"d3 z3||

X:2
T:Two Voices
M:4/4
Q:1/4=90
V:1 clef=treble name="Upper"
V:2 clef=bass name="Lower"
K:G
[V:1] (3GAB c2 .d2 !fermata!e2|H g8|]
[V:2] G,4 D,4|G,8|]

X:3
M:3/4
K:C
C2 E2 G2|c6|]
w:hel-lo the world
''';

const _musicXml = '''<?xml version="1.0" encoding="UTF-8"?>
<score-partwise version="4.0">
  <work><work-title>Evening Song</work-title></work>
  <identification><creator type="composer">A. Writer</creator></identification>
  <part-list>
    <score-part id="P1"><part-name>Flute</part-name></score-part>
    <score-part id="P2"><part-name>Cello</part-name></score-part>
  </part-list>
  <part id="P1">
    <measure number="1">
      <attributes><divisions>1</divisions><key><fifths>0</fifths></key>
        <time><beats>4</beats><beat-type>4</beat-type></time>
        <clef><sign>G</sign><line>2</line></clef></attributes>
      <note><pitch><step>C</step><octave>5</octave></pitch><duration>2</duration><type>half</type></note>
      <note><pitch><step>E</step><octave>5</octave></pitch><duration>2</duration><type>half</type></note>
    </measure>
  </part>
  <part id="P2">
    <measure number="1">
      <attributes><divisions>1</divisions><key><fifths>0</fifths></key>
        <time><beats>4</beats><beat-type>4</beat-type></time>
        <clef><sign>F</sign><line>4</line></clef></attributes>
      <note><pitch><step>C</step><octave>3</octave></pitch><duration>4</duration><type>whole</type></note>
    </measure>
  </part>
</score-partwise>
''';

const _lilyPond = r'''
\version "2.24.0"
\header { title = "Little Round" composer = "B. Maker" }
\relative c' { \time 3/4 c4 d e | f2. | g4 f e | d2. \bar "|." }
''';

void main() {
  late Uint8List font;
  late String metadata;

  setUpAll(() {
    font = File('assets/fonts/bravura/Bravura.otf').readAsBytesSync();
    metadata = File('assets/fonts/bravura/bravura_metadata.json')
        .readAsStringSync();
  });

  List<Engraved> engrave(NotationFormat format, List<int> bytes) =>
      engraveNotationWith(
        format,
        Uint8List.fromList(bytes),
        font,
        metadata,
      ).scores;

  test('formats come from the extension', () {
    expect(NotationFormat.of('Tunes.ABC'), NotationFormat.abc);
    expect(NotationFormat.of('a.musicxml'), NotationFormat.musicXml);
    expect(NotationFormat.of('a.xml'), NotationFormat.musicXml);
    expect(NotationFormat.of('a.mxl'), NotationFormat.musicXml);
    expect(NotationFormat.of('a.mscz'), NotationFormat.museScore);
    expect(NotationFormat.of('a.mscx'), NotationFormat.museScore);
    expect(NotationFormat.of('a.ly'), NotationFormat.lilyPond);
    expect(NotationFormat.of('a.pdf'), isNull);
    for (final ext in ['abc', 'musicxml', 'mxl', 'mscz', 'ly']) {
      expect(ImportKind.of('x.$ext'), ImportKind.notation);
      expect(ImportKind.importable, contains(ext));
    }
  });

  group('splitAbcTunes', () {
    test('one per X:, each with the file header', () {
      final tunes = splitAbcTunes(_book);
      expect(tunes, hasLength(3));
      for (final t in tunes) {
        expect(t, startsWith('%abc-2.1'));
        expect(t, contains('L:1/8'));
      }
      expect(tunes[0], contains('T:The Morning Walk'));
      expect(tunes[0], isNot(contains('T:Two Voices')));
      expect(tunes[2], contains('w:hel-lo'));
    });

    test('a file without X: is one tune', () {
      const abc = 'T:Lone\nK:C\nCDEF|]\n';
      expect(splitAbcTunes(abc), [abc]);
    });

    test('reads Windows line ends', () {
      final tunes = splitAbcTunes('X:1\r\nK:C\r\nC|]\r\nX:2\r\nK:G\r\nG|]');
      expect(tunes, ['X:1\nK:C\nC|]', 'X:2\nK:G\nG|]']);
    });
  });

  group('text between tunes', () {
    const tune = 'X:1\nT:A\nM:4/4\nL:1/4\nK:C\nCDEF|GABc|]\n';
    int bars(String abc) => abcStaves(abc).staves.first.measures.length;

    test('is not read as notes', () {
      for (final text in [
        'The second tune was collected in Donegal\nby A. Byrne | a friend.',
        '<br>',
        '----------',
        'N: a dance',
      ]) {
        expect(bars('$tune\n$text\n'), 2, reason: text);
      }
    });

    test('goes, but music after a blank line stays', () {
      expect(bars('$tune\nPlayed twice.\n\nW:Words\n\ncBAG|FEDC|]\n'), 4);
      expect(bars('$tune\n"Am"!trill!A2 [K:Dm]c2| % the end\n'), 3);
      expect(bars('X:1\nL:1/4\nK:C\n\nCDEF\n'), 1);
      // Each voice after a blank line of its own.
      final voices = abcStaves(
        'X:1\nL:1/4\nK:C\nV:1\nCDEF|\n\nV:2\n\nC,D,E,F,|\n\nThe end.\n',
      );
      expect([for (final s in voices.staves) s.measures.length], [1, 1]);
    });

    test('still counts in the tune’s fingerprint', () {
      const text = '$tune\nSome text.\n';
      final tunes = engrave(NotationFormat.abc, utf8.encode('$text$tune'));
      expect(tunes.first.source, splitAbcTunes('$text$tune').first);
      expect(tunes.first.source, contains('Some text.'));
    });
  });

  group('ABC', () {
    test('engraves every tune of a book to its own PDF', () {
      final tunes = engrave(NotationFormat.abc, utf8.encode(_book));
      expect(
        [for (final t in tunes) t.title],
        ['The Morning Walk', 'Two Voices', ''],
      );
      expect(tunes.first.composer, 'Trad.');
      for (final t in tunes) {
        expect(latin1.decode(t.pdf), startsWith('%PDF'));
        expect(t.source, isNotNull);
      }
      expect(_pageText(tunes.first.pdf), contains('(The Morning Walk) Tj'));
    });

    test('prints lyrics and every voice by name', () {
      final tunes = engrave(NotationFormat.abc, utf8.encode(_book));
      expect(_pageText(tunes[2].pdf), contains('(world) Tj'));
      final voices = _pageText(tunes[1].pdf);
      expect(voices, contains('(Upper) Tj'));
      expect(voices, contains('(Lower) Tj'));
    });

    test('leaves out tunes it cannot read, fails when none', () {
      final tunes = engrave(
        NotationFormat.abc,
        utf8.encode('X:1\nT:No key\n\nX:2\nT:Fine\nK:C\nCDEF|]\n'),
      );
      expect([for (final t in tunes) t.title], ['Fine']);
      expect(
        () => engrave(NotationFormat.abc, utf8.encode('just some text')),
        throwsFormatException,
      );
    });
  });

  group('MusicXML', () {
    void expectEveningSong(List<Engraved> scores) {
      final s = scores.single;
      expect(s.title, 'Evening Song');
      expect(s.composer, 'A. Writer');
      expect(s.source, isNull);
      final page = _pageText(s.pdf);
      expect(page, contains('(Evening Song) Tj'));
      expect(page, contains('(Flute) Tj'));
      expect(page, contains('(Cello) Tj'));
    }

    test('engraves every part of a plain file', () {
      expectEveningSong(
        engrave(NotationFormat.musicXml, utf8.encode(_musicXml)),
      );
    });

    test('reads a compressed .mxl', () {
      expectEveningSong(
        engrave(NotationFormat.musicXml, writeMusicXmlToMxl(_musicXml)),
      );
    });

    test('a file that is not MusicXML fails', () {
      expect(
        () => engrave(NotationFormat.musicXml, utf8.encode('<html></html>')),
        throwsFormatException,
      );
    });
  });

  group('MuseScore', () {
    // Our own score, written out by the package's MuseScore writer.
    final mscx = scoreToMscx(
      Score.simple(
        notes: 'c4:q d4 e4 f4 | g4:h g4:h',
        metadata: const ScoreMetadata(title: 'Steps', composer: 'C. Smith'),
      ),
    );

    test('reads plain .mscx and compressed .mscz', () {
      for (final bytes in [utf8.encode(mscx), writeMsczFromMscx(mscx)]) {
        final s = engrave(NotationFormat.museScore, bytes).single;
        expect(s.title, 'Steps');
        expect(s.composer, 'C. Smith');
        expect(_pageText(s.pdf), contains('(Steps) Tj'));
      }
    });
  });

  group('LilyPond', () {
    test('reads the header and the music', () {
      final s = engrave(NotationFormat.lilyPond, utf8.encode(_lilyPond)).single;
      expect(s.title, 'Little Round');
      expect(s.composer, 'B. Maker');
      expect(_pageText(s.pdf), contains('(Little Round) Tj'));
    });
  });

  group('parts of different length', () {
    /// Two staves in LilyPond, the second [meter] and two bars long.
    String staves(String meter, String bars) =>
        '''
<< \\new Staff { \\time 3/4 c'4 d' e' | f'2. | \\time 2/4 g'4 f' | d'2 }
   \\new Staff { \\clef bass \\time $meter $bars } >>
''';

    test('are engraved, the shorter one resting at the end', () {
      final score = withEvenBars(
        multiPartFromLilyPond(staves('3/4', 'c2. | d2.')),
      );
      final [upper, lower] = score.parts;
      expect(lower.measures, hasLength(upper.measures.length));
      expect(lower.measures[1].elements.single, isA<NoteElement>());
      expect(
        [for (final m in lower.measures.skip(2)) m.elements.single.duration],
        [NoteDuration.half, NoteDuration.half],
      );
      expect(lower.measures[2].timeChange, upper.measures[2].timeChange);

      final flute = _musicXml.indexOf('</measure>') + '</measure>'.length;
      final longFlute = _musicXml.replaceRange(
        flute,
        flute,
        '<measure number="2"><note><rest/><duration>4</duration></note>'
        '</measure>',
      );
      for (final (format, text) in [
        (NotationFormat.lilyPond, staves('3/4', 'c2. | d2.')),
        (NotationFormat.musicXml, longFlute),
        (
          NotationFormat.abc,
          'X:1\nM:4/4\nL:1/4\nK:C\nV:1\nCDEF|GABc|]\nV:2\nC4|]\n',
        ),
      ]) {
        final s = engrave(format, utf8.encode(text)).single;
        expect(latin1.decode(s.pdf), startsWith('%PDF'), reason: '$format');
      }
    });

    test('whose bars don’t match are not guessed at', () {
      expect(
        () => engrave(
          NotationFormat.lilyPond,
          utf8.encode(staves('4/4', 'c1 | d1')),
        ),
        throwsFormatException,
      );
    });
  });

  group('readUnits', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    XFile file(String name, String body) => XFile.fromData(
      Uint8List.fromList(utf8.encode(body)),
      name: name,
      path: name,
    );

    test('an ABC book reads as one score per tune', () async {
      final reads = await readUnits(
        ImportUnit(ImportKind.notation, [file('book.abc', _book)]),
      );
      expect(
        [for (final r in reads) r.title],
        ['The Morning Walk', 'Two Voices', ''],
      );
      expect({for (final r in reads) r.fingerprint}, hasLength(3));
    });

    test('a tune that cannot be read is left out, and counted', () async {
      // No key, and a group of no notes.
      const bad = 'X:7\nT:No key\n\nX:8\nT:Broken\nK:C\n(0ABC|]\n\n';
      var leftOut = 0;
      final reads = await readUnits(
        ImportUnit(ImportKind.notation, [file('book.abc', '$bad$_book')]),
        onLeftOut: (tunes) => leftOut = tunes,
      );
      expect(reads, hasLength(3));
      expect(leftOut, 2);
    });

    test('files saved as Windows-1252 keep their accents', () async {
      XFile old(String name, String body) =>
          XFile.fromData(latin1.encode(body), name: name, path: name);
      final tune = await readUnits(
        ImportUnit(ImportKind.notation, [
          old('a.abc', 'X:1\nT:Été\nC:Fauré\nK:C\nCDEF|\n'),
        ]),
      );
      expect((tune.single.title, tune.single.composer), ('Été', 'Fauré'));
      final song = await readUnits(
        ImportUnit(ImportKind.chordPro, [
          old('a.cho', '{title: Café}\n[C]Olé'),
        ]),
      );
      expect(song.single.title, 'Café');
    });

    test('a MusicXML file reads as one score', () async {
      final reads = await readUnits(
        ImportUnit(ImportKind.notation, [file('song.musicxml', _musicXml)]),
      );
      expect(reads.single.title, 'Evening Song');
      expect(reads.single.composer, 'A. Writer');
    });

    test('a file with no music is unreadable', () async {
      await expectLater(
        readUnits(ImportUnit(ImportKind.notation, [file('x.abc', 'hello')])),
        throwsA(
          isA<ImportFailure>().having(
            (e) => e.problem,
            'problem',
            ImportProblem.unreadable,
          ),
        ),
      );
    });
  });

  test('every page of a TIFF comes in, without its thumbnails', () async {
    final reads = await readUnits(
      ImportUnit(ImportKind.image, [
        XFile.fromData(
          _tiff([(30, 40, false), (3, 4, true), (40, 30, false)]),
          path: 'scan.tif',
        ),
      ]),
    );
    await pdfrxInitialize();
    final doc = await PdfDocument.openData(reads.single.pdf);
    addTearDown(doc.dispose);
    expect([for (final p in doc.pages) p.width > p.height], [false, true]);
  });

  test('every kind of file that can be imported can be picked', () {
    expect(ImportKind.importable, containsAll(['msb', '4sb']));
  });
}

/// [pdf]'s page drawing, its Flate streams unpacked, as text.
String _pageText(Uint8List pdf) {
  final raw = latin1.decode(pdf);
  final out = StringBuffer(raw);
  for (final m in RegExp(r'/FlateDecode >>\nstream\n').allMatches(raw)) {
    final end = raw.indexOf('\nendstream', m.end);
    try {
      out.write(latin1.decode(zlib.decode(pdf.sublist(m.end, end))));
    } on FormatException {
      // Not a stream we can read: leave it out.
    }
  }
  return out.toString();
}

/// An uncompressed gray TIFF of [pages]: width, height, and whether it's a
/// small copy of another.
Uint8List _tiff(List<(int, int, bool)> pages) {
  final out = BytesBuilder();
  void u16(int v) => out.add([v & 255, v >> 8]);
  void u32(int v) {
    u16(v & 0xFFFF);
    u16(v >> 16);
  }

  out.add('II'.codeUnits);
  u16(42);
  u32(8);
  for (final (i, (w, h, small)) in pages.indexed) {
    final tags = {
      254: small ? 1 : 0,
      256: w,
      257: h,
      258: 8,
      259: 1,
      262: 1,
      273: 0,
      277: 1,
      278: h,
      279: w * h,
    };
    final pixels = out.length + 2 + tags.length * 12 + 4;
    tags[273] = pixels;
    u16(tags.length);
    for (final MapEntry(key: tag, :value) in tags.entries) {
      u16(tag);
      u16(4);
      u32(1);
      u32(value);
    }
    u32(i == pages.length - 1 ? 0 : pixels + w * h);
    out.add(List.filled(w * h, 200));
  }
  return out.toBytes();
}
