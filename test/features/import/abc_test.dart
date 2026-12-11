import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/import/job/abc.dart';
import 'package:encore_sheets/features/import/job/import_readers.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';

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

void main() {
  late Uint8List font;
  late String metadata;

  setUpAll(() {
    font = File('assets/fonts/bravura/Bravura.otf').readAsBytesSync();
    metadata = File('assets/fonts/bravura/bravura_metadata.json')
        .readAsStringSync();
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

  group('engraveAbcWith', () {
    test('engraves every tune of a book to its own PDF', () {
      final tunes = engraveAbcWith(_book, font, metadata);
      expect(
        [for (final t in tunes) t.title],
        ['The Morning Walk', 'Two Voices', ''],
      );
      expect(tunes.first.composer, 'Trad.');
      for (final t in tunes) {
        final text = latin1.decode(t.pdf);
        expect(text, startsWith('%PDF'));
        expect(text, contains('/FontFile3'), reason: 'Bravura embedded');
      }
      expect(_pageText(tunes.first.pdf), contains('(The Morning Walk) Tj'));
    });

    test('prints lyrics and every voice', () {
      final tunes = engraveAbcWith(_book, font, metadata);
      expect(_pageText(tunes[2].pdf), contains('(world) Tj'));
      final voices = _pageText(tunes[1].pdf);
      expect(voices, contains('(Upper) Tj'));
      expect(voices, contains('(Lower) Tj'));
    });

    test('leaves out tunes it cannot read, fails when none', () {
      final tunes = engraveAbcWith(
        'X:1\nT:No key\n\nX:2\nT:Fine\nK:C\nCDEF|]\n',
        font,
        metadata,
      );
      expect([for (final t in tunes) t.title], ['Fine']);
      expect(
        () => engraveAbcWith('just some text', font, metadata),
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

    test('an .abc file reads as one score per tune', () async {
      expect(ImportKind.of('Tunes.ABC'), ImportKind.abc);
      expect(ImportKind.importable, contains('abc'));
      final reads = await readUnits(
        ImportUnit(ImportKind.abc, [file('book.abc', _book)]),
      );
      expect(
        [for (final r in reads) r.title],
        ['The Morning Walk', 'Two Voices', ''],
      );
      expect({for (final r in reads) r.fingerprint}, hasLength(3));
    });

    test('a file with no tune is unreadable', () async {
      await expectLater(
        readUnits(ImportUnit(ImportKind.abc, [file('x.abc', 'hello')])),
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
