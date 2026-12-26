import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/forscore/fsb_file.dart';
import 'package:encore_sheets/features/import/other_apps/forscore/fsb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'fsb_fixture.dart';
import 'msb_fixture.dart' show fixturePdf, lockedPdf;

late Directory _dir;

Future<String> _write(FsbFixture f) async =>
    f.write(await _dir.createTemp('fx'));

void main() {
  setUpAll(() async {
    await pdfrxInitialize();
    _dir = await Directory.systemTemp.createTemp('fsb_test');
    await AppStorage.init(dir: _dir);
  });

  tearDownAll(() async {
    try {
      await _dir.delete(recursive: true);
    } on FileSystemException {
      // Windows may hold a file open a moment longer.
    }
  });

  test('length fields: space-padded decimals only', () {
    List<int> f(String s) => latin1.encode(s);
    expect(parseFsbLength(f(FsbFixture.length(1234))), 1234);
    expect(parseFsbLength(f('0'.padLeft(16))), 0);
    expect(parseFsbLength(f('+12'.padLeft(16))), 12);
    expect(parseFsbLength(f('12\t\u0000'.padLeft(16))), 12);
    expect(parseFsbLength(f('-12'.padLeft(16))), isNull);
    expect(parseFsbLength(f('1 2'.padLeft(16))), isNull);
    expect(parseFsbLength(f('12ab'.padLeft(16))), isNull);
    expect(parseFsbLength(f(''.padLeft(16))), isNull);
    expect(parseFsbLength(f('12')), isNull); // short
  });

  test('names stay inside the folder they are written to', () {
    expect(fsbSafePath('Scores/Waltz.pdf'), 'Scores/Waltz.pdf');
    expect(fsbSafePath('/Scores//./Waltz.pdf'), 'Scores/Waltz.pdf');
    expect(fsbSafePath(r'Scores\Waltz.pdf'), 'Scores/Waltz.pdf');
    expect(fsbSafePath('../Waltz.pdf'), isNull);
    expect(fsbSafePath('Scores/../../Waltz.pdf'), isNull);
    expect(fsbSafePath(r'C:\Waltz.pdf'), isNull);
    expect(fsbSafePath('Suite: Air.pdf'), 'Suite: Air.pdf');
    expect(fsbSafePath('/'), isNull);
  });

  for (final (header, kind) in [
    ('<--4SBV03-->', FsbKind.archive),
    ('<--4SBV02-->', FsbKind.backup),
  ]) {
    test('lists a $kind without unpacking it', () async {
      final f = FsbFixture(header: header)
        ..add('a.pdf', utf8.encode('one'))
        ..add('Folder/b.plist', utf8.encode('two'));
      final index = await indexFsb(await _write(f));
      expect(index.kind, kind);
      expect(index.records.map((r) => r.path), ['a.pdf', 'Folder/b.plist']);
      expect(index.records.last.fileName, 'b.plist');
      expect(index.damaged, isFalse);
    });
  }

  test('reads gzip, zlib and raw records alike', () async {
    final data = utf8.encode('%PDF-1.4 ${'x' * 5000}');
    final f = FsbFixture()
      ..add('g', data)
      ..add('z', data, packing: FsbFixturePacking.zlib)
      ..add('r', data, packing: FsbFixturePacking.raw)
      ..add('empty', const [], packing: FsbFixturePacking.raw);
    final path = await _write(f);
    final index = await indexFsb(path);
    for (final r in index.records.take(3)) {
      expect(await readFsbRecord(path, r), data);
      final head = await readFsbHead(path, r, 100);
      expect(head, hasLength(100));
      expect(looksLikePdf(head), isTrue);
    }
    expect(await readFsbRecord(path, index.records.last), isEmpty);
    final out = '${(await _dir.createTemp('out')).path}/g';
    await copyFsbRecord(path, index.records.first, out);
    expect(File(out).readAsBytesSync(), data);
  });

  test('refuses files that are not forScore backups', () async {
    final path = await _write(FsbFixture(header: '<--4SBV09-->'));
    await expectLater(indexFsb(path), throwsA(isA<FsbFormatException>()));
    await expectLater(
      openForScoreBackup(path, name: 'x'),
      throwsA(isA<FsbFormatException>()),
    );
  });

  test('a header alone is an empty backup', () async {
    final index = await indexFsb(await _write(FsbFixture()));
    expect(index.records, isEmpty);
    expect(index.damaged, isFalse);
  });

  test('keeps what comes before damage', () async {
    final cut = FsbFixture()
      ..add('a.pdf', utf8.encode('one'))
      ..addBytes(latin1.encode(FsbFixture.length(5)))
      ..addBytes(latin1.encode(FsbFixture.length(999)))
      ..addBytes(utf8.encode('b.pdfshort'));
    final cutIndex = await indexFsb(await _write(cut));
    expect(cutIndex.records.single.name, 'a.pdf');
    expect(cutIndex.damaged, isTrue);

    final garbled = FsbFixture()
      ..add('a.pdf', utf8.encode('one'))
      ..addBytes(latin1.encode('not a number at all'));
    final garbledIndex = await indexFsb(await _write(garbled));
    expect(garbledIndex.records, hasLength(1));
    expect(garbledIndex.damaged, isTrue);

    final badName = FsbFixture()
      ..addRaw([0xff, 0xfe], gzip.encode([1]))
      ..add('c.pdf', utf8.encode('three'));
    final badIndex = await indexFsb(await _write(badName));
    expect(badIndex.unreadNames, 1);
    expect(badIndex.records.single.name, 'c.pdf');
  });

  test('imports each PDF, titled by its file name', () async {
    final waltz = await fixturePdf(2, label: 'Waltz');
    final reel = await fixturePdf(3, label: 'Reel');
    final f = FsbFixture()
      ..add('Scores/Waltz in A.pdf', waltz)
      ..add('Reel', reel, packing: FsbFixturePacking.zlib)
      ..add('Copy of Waltz.pdf', waltz)
      ..add('library.plist', utf8.encode('<plist/>'))
      ..add('../Escape.pdf', waltz)
      ..addRaw(utf8.encode('Broken.pdf'), [0x1f, 0x8b, 1, 2, 3]);
    final path = await _write(f);

    final backup = await openForScoreBackup(path, name: 'Library');
    expect(backup.app, OtherApp.forScore);
    expect(backup.onlyFiles, isTrue);
    expect(backup.count(OtherAppPart.scores), 2);
    expect(backup.parts, [OtherAppPart.scores]);
    expect(backup.duplicates, 0);

    final result = await backup.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}),
      progress: (_) {},
      cancelled: () => false,
    );
    await backup.source!.dispose();
    expect(result.scores, 2);
    expect(result.notes[OtherAppNote.otherFiles], 1);
    expect(result.notes[OtherAppNote.unreadFiles], 2); // ../ and Broken
    expect(result.notes[OtherAppNote.damaged], isNull);

    final lib = Library.shared;
    final w = lib.scores.firstWhere((s) => s.title == 'Waltz in A');
    expect(w.pages, 2);
    final r = lib.scores.firstWhere((s) => s.title == 'Reel');
    expect(r.pages, 3);

    // Again: both are found, nothing is added.
    final again = await openForScoreBackup(path, name: 'Library');
    expect(again.duplicates, 2);
    final before = lib.scores.length;
    final second = await again.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}),
      progress: (_) {},
      cancelled: () => false,
    );
    expect(second.scores, 0);
    expect(second.duplicates, 2);
    expect(lib.scores.length, before);
  });

  test('with Scores off, scores not in the library are skipped', () async {
    final f = FsbFixture()
      ..add('Gavotte.pdf', await fixturePdf(1, label: 'Gavotte'));
    final backup = await openForScoreBackup(await _write(f), name: 'L');
    final before = Library.shared.scores.length;
    final result = await backup.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.categories}),
      progress: (_) {},
      cancelled: () => false,
    );
    expect(result.scores, 0);
    expect(result.notes[OtherAppNote.notInLibrary], 1);
    expect(Library.shared.scores.length, before);
  });

  test('asks about titles the library has, and can stop', () async {
    final f = FsbFixture()
      ..add('Reel.pdf', await fixturePdf(1, label: 'Other reel'))
      ..add('Jig.pdf', await fixturePdf(1, label: 'Jig'));
    final backup = await openForScoreBackup(await _write(f), name: 'L');
    expect(backup.sameTitles, ['Reel']);

    var calls = 0;
    final result = await backup.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}, skipTitles: {}),
      progress: (_) {},
      cancelled: () => ++calls > 1,
    );
    expect(result.cancelled, isTrue);
    expect(result.scores, 1);
  });

  test('a PDF with a colon in its name comes in', () async {
    final f = FsbFixture()
      ..add('Suite: Air.pdf', await fixturePdf(1, label: 'Air'));
    final backup = await openForScoreBackup(await _write(f), name: 'L');
    final result = await backup.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}),
      progress: (_) {},
      cancelled: () => false,
    );
    expect(result.scores, 1);
    expect(result.notes[OtherAppNote.unreadFiles], isNull);
    expect(Library.shared.scores.map((s) => s.title), contains('Suite: Air'));
  });

  test('PDFs that don’t open are left out, and said so', () async {
    final f = FsbFixture()
      ..add('Waltz.pdf', await fixturePdf(1, label: 'Opens'))
      ..add('Damaged.pdf', utf8.encode('%PDF-1.4 nothing more'))
      ..add('Locked.pdf', lockedPdf());
    final library = Library.fromJson(const {'scores': <Object?>[]});
    final b = await openForScoreBackup(
      await _write(f),
      name: 'x',
      library: library,
    );
    final source = b.source as FsbSource;
    expect(source.units.map((u) => u.title), ['Waltz']);
    expect((source.unread, source.locked, source.missing), (1, 1, 0));
  });
}
