import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/forscore/fsb_library.dart';
import 'package:encore_sheets/features/import/other_apps/forscore/fsb_source.dart';
import 'package:encore_sheets/features/import/other_apps/forscore/unicode_compose.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'bplist_writer.dart';
import 'fsb_fixture.dart';
import 'msb_fixture.dart' show fixturePdf;

late Directory _dir;

/// "Études", as Apple file systems store it: E + a combining acute.
const _etudesNfd = 'E\u0301tudes';

/// An archive with a library list: a waltz with details, a bookmark, a
/// track and drawings; a book of études (stored decomposed) with two
/// bookmarked pieces; a score whose PDF is missing; two setlists.
Future<String> _archive() async {
  final plist = <String, Object?>{
    'Waltz.pdf|title': 'Waltz in A',
    'Waltz.pdf|composer': 'Chopin',
    'Waltz.pdf|genre': 'Romantic',
    'Waltz.pdf|key': 611,
    'Waltz.pdf|keywords': 'piano',
    'Waltz.pdf|labels': 'solo, recital',
    'Waltz.pdf|libraries': 'Concerts',
    'Waltz.pdf|rating': 4,
    'Waltz.pdf|difficulty': 2,
    'Waltz.pdf|bpm': 90,
    'Waltz.pdf|signature': '3/4',
    'Waltz.pdf|added': DateTime.utc(2025, 3, 1),
    'Waltz.pdf|bookmarks': [
      {'Title': 'Trio', 'First Page': 2, 'Last Page': 0, 'Identifier': 'a'},
      // An iCloud copy of the same bookmark.
      {'Title': 'Trio', 'First Page': 2, 'Last Page': 0, 'Identifier': 'b'},
    ],
    'Waltz.pdf|Tracks': [
      {'Song Title': 'waltz.mp3', 'Song ID': -1},
    ],
    'Waltz.pdf|2|textAnnotations': [
      {'text': 'Slower'},
    ],
    'Waltz.pdf|1|offset': '{0, 0}',
    '$_etudesNfd.pdf|title': _etudesNfd,
    '$_etudesNfd.pdf|bookmarks': [
      {'Title': 'Op. 10 No. 2', 'First Page': 3, 'Last Page': 4, 'Key': 210},
      {
        'Title': 'Op. 10 No. 1',
        'First Page': 1,
        'Last Page': 2,
        'Composer': 'Chopin',
      },
    ],
    'Gone.pdf|title': 'Gone',
    '&SYS;setlists': ['&SET;Gig'],
    '&SET;Gig': [
      {
        'Title': 'Op. 10 No. 2',
        'FilePath': '$_etudesNfd.pdf',
        'First Page': '3',
        'Last Page': '4',
        'Identifier': 'x',
      },
      {'Title': 'Waltz in A', 'FilePath': 'Waltz.pdf', 'Identifier': 'y'},
      {'Title': 'Gone', 'FilePath': 'Gone.pdf', 'Identifier': 'z'},
    ],
    '&SET;Practice': ['Waltz.pdf'],
    '&SYS;interfaceStyle': 1,
    'stamps.plist': [
      Uint8List.fromList([0x89, 0x50]),
    ],
  };
  final f = FsbFixture()
    ..add('Archive 2026-04-16 16-38-32.4sb', writeBplist(plist))
    ..add('{%DOCUMENTS_DIR%}/Waltz.pdf', await fixturePdf(3, label: 'Waltz'))
    ..add(
      '{%DOCUMENTS_DIR%}/$_etudesNfd.pdf',
      await fixturePdf(4, label: 'Etude'),
    )
    ..add('{%DOCUMENTS_DIR%}/waltz.mp3', List.filled(500, 7))
    ..add('{%DOCUMENTS_DIR%}/notes.csv', [1, 2, 3])
    ..add('{%AUX_DIR%}/Waltz.pdf|1.png', [0x89, 0x50])
    ..add('{%AUX_DIR%}/Waltz.pdf|1.4se', [1])
    ..add('{%AUX_DIR%}/Waltz.pdf|template.4se', [1]);
  return f.write(await _dir.createTemp('fx'));
}

void main() {
  setUpAll(() async {
    await pdfrxInitialize();
    _dir = await Directory.systemTemp.createTemp('fsb_lib_test');
    await AppStorage.init(dir: _dir);
  });

  tearDownAll(() async {
    try {
      await _dir.delete(recursive: true);
    } on FileSystemException {
      // Windows may hold a file open a moment longer.
    }
  });

  test('key codes: letter, accidental, mode', () {
    expect(fsKey(611), (note: 'A', minor: true));
    expect(fsKey(210), (note: 'D', minor: false));
    expect(fsKey('700'), (note: 'B♭', minor: false));
    expect(fsKey(421), (note: 'F♯', minor: true));
    expect(fsKey(0), isNull);
    expect(fsKey(631), isNull);
    expect(fsKey(612), isNull);
    expect(fsKey(811), isNull);
  });

  test('decomposed names are composed again', () {
    expect(composeUnicode('E\u0301tudes'), '\u00c9tudes');
    expect(
      composeUnicode('Schu\u0308ne Mu\u0308llerin'),
      'Sch\u00fcne M\u00fcllerin',
    );
    expect(composeUnicode('\u1100\u1161'), '\uac00'); // Hangul
    expect(composeUnicode('\u30ab\u3099'), '\u30ac'); // kana with dakuten
    expect(composeUnicode('Plain'), 'Plain');
  });

  test('reads the library list', () {
    final lib = readFsLibrary({
      'A.pdf|bookmarks': [
        {'Title': 'Late', 'First Page': 5, 'Last Page': 6},
        {'Title': 'Early', 'First Page': 1, 'Last Page': 0},
        {'Title': 'No page'},
      ],
      'A.pdf|libraries': ['One, Two', 'Three'],
      '&SET;Orphan': [
        {'FilePath': 'A.pdf'},
        42,
      ],
    });
    final a = lib.scores['A.pdf']!;
    expect(a.bookmarks.map((b) => (b.title, b.first, b.last)), [
      ('Early', 0, 0),
      ('Late', 4, 5),
    ]);
    expect(a.libraries, ['One', 'Two', 'Three']);
    // Setlists missing from &SYS;setlists still come in.
    expect(lib.setlists.single.name, 'Orphan');
    expect(lib.setlists.single.entries.single.file, 'A.pdf');
  });

  test('imports details, bookmarks, items, setlists and libraries', () async {
    final path = await _archive();
    final backup = await openForScoreBackup(path, name: 'Archive', temp: _dir);
    expect(backup.onlyFiles, isFalse);
    expect(backup.count(OtherAppPart.scores), 4); // 2 PDFs + 2 items
    expect(backup.count(OtherAppPart.setlists), 2);
    expect(backup.count(OtherAppPart.bookmarks), 1);
    expect(backup.count(OtherAppPart.categories), 5);
    expect(backup.collections, 1);
    expect(backup.missingFiles, 1);
    expect(backup.audioBytes, greaterThan(0));

    final result = await backup.source!.run(
      const OtherAppChoices(
        parts: {
          OtherAppPart.scores,
          OtherAppPart.setlists,
          OtherAppPart.bookmarks,
          OtherAppPart.categories,
        },
        collectionsAs: CollectionsAs.tags,
      ),
      progress: (_) {},
      cancelled: () => false,
    );
    expect(result.scores, 4);
    expect(result.setlists, 2);
    expect(result.missing, 1);
    expect(result.notes[OtherAppNote.markedPages], 2);
    expect(result.notes[OtherAppNote.otherFiles], 1); // notes.csv

    final lib = Library.shared;
    Score byTitle(String t) => lib.scores.firstWhere((s) => s.title == t);
    final waltz = byTitle('Waltz in A');
    expect(waltz.composer, 'Chopin');
    expect(waltz.era, 'Romantic');
    expect(waltz.keySignature, 'A minor');
    expect(waltz.rating, 4);
    expect(waltz.difficulty, 3); // forScore's 2 of 3
    expect(waltz.tags, containsAll(['piano', 'Concerts']));
    final label = lib
        .categoriesOf(lib.libraries.first.uid)
        .firstWhere((c) => c.name == 'Label');
    expect(waltz.valuesIn(label.uid), ['solo', 'recital']);
    final marks = ScoreMarks.of(waltz.id);
    expect(marks.bookmarks.single.title, 'Trio');
    expect(marks.bookmarks.single.start, 1);

    final etudes = byTitle('\u00c9tudes');
    expect(etudes.pages, 4);
    final one = byTitle('Op. 10 No. 1');
    final two = byTitle('Op. 10 No. 2');
    expect(one.isItem && two.isItem, isTrue);
    expect((one.from, one.to), (0, 1));
    expect((two.from, two.to), (2, 3));
    expect(one.composer, 'Chopin');
    expect(two.keySignature, 'D major');

    final gig = lib.setlists.firstWhere((s) => s.name == 'Gig');
    expect(gig.scoreIds, [two.id, waltz.id]);
    final practice = lib.setlists.firstWhere((s) => s.name == 'Practice');
    expect(practice.scoreIds, [waltz.id]);

    // Again: everything is found, nothing is added.
    final again = await openForScoreBackup(path, name: 'Archive', temp: _dir);
    expect(again.duplicates, 4);
    final before = lib.scores.length;
    final second = await again.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}),
      progress: (_) {},
      cancelled: () => false,
    );
    expect(second.duplicates, 4);
    expect(lib.scores.length, before);

    // Scores off: bookmarks and details go onto the scores already here,
    // without doubling what they have.
    lib.update(lib.byId(waltz.id).copyWith(rating: 1));
    final onto = await openForScoreBackup(path, name: 'Archive', temp: _dir);
    final third = await onto.source!.run(
      const OtherAppChoices(
        parts: {OtherAppPart.bookmarks, OtherAppPart.categories},
      ),
      progress: (_) {},
      cancelled: () => false,
    );
    expect(third.scores, 0);
    expect(third.addedTo, 4);
    expect(third.notes[OtherAppNote.notInLibrary], isNull);
    expect(lib.scores.length, before);
    expect(ScoreMarks.of(waltz.id).bookmarks, hasLength(1));
    expect(lib.byId(waltz.id).rating, 1); // its own stays

    // Its PDF now has another number of pages: bookmarks are left out.
    ScoreMarks.of(waltz.id)
      ..bookmarks.clear()
      ..changed();
    lib.update(lib.byId(waltz.id).copyWith(pages: 2));
    final changed = await openForScoreBackup(path, name: 'Archive', temp: _dir);
    final fourth = await changed.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.bookmarks}),
      progress: (_) {},
      cancelled: () => false,
    );
    expect(fourth.notes[OtherAppNote.pagesDiffer], 1);
    expect(ScoreMarks.of(waltz.id).bookmarks, isEmpty);
  });

  test('a setlist gets its own piece of two starting on one page', () async {
    Map<String, Object?> piece(String title, int last) => {
      'Title': title,
      'First Page': 1,
      'Last Page': last,
    };
    final path =
        await (FsbFixture()
              ..add(
                'A.4sb',
                writeBplist({
                  'Suite.pdf|title': 'Suites',
                  'Suite.pdf|bookmarks': [
                    piece('Suite 1', 4),
                    piece('Allemande', 2),
                  ],
                  '&SYS;setlists': ['&SET;Dances'],
                  '&SET;Dances': [
                    for (final t in ['Allemande', 'Suite 1', 'Renamed'])
                      {...piece(t, 2), 'FilePath': 'Suite.pdf'},
                  ],
                }),
              )
              ..add(
                '{%DOCUMENTS_DIR%}/Suite.pdf',
                await fixturePdf(5, label: 'Suite'),
              ))
            .write(await _dir.createTemp('fx'));
    final backup = await openForScoreBackup(path, name: 'x');
    await backup.source!.run(
      OtherAppChoices(parts: OtherAppPart.values.toSet()),
      progress: (_) {},
      cancelled: () => false,
    );
    final library = Library.shared;
    final dances = library.setlists.firstWhere((l) => l.name == 'Dances');
    final titles = [for (final id in dances.scoreIds) library.byId(id).title];
    expect(titles.take(2), ['Allemande', 'Suite 1']);
    // One by no name here is still one starting there.
    expect(titles.last, isIn(['Allemande', 'Suite 1']));
  });

  test('stopped part way, setlists wait for the whole import', () async {
    final f = FsbFixture()
      ..add(
        'Archive.4sb',
        writeBplist({
          for (final n in ['One', 'Two']) 'Stop$n.pdf|title': 'Stop $n',
          '&SYS;setlists': ['&SET;Stopped'],
          '&SET;Stopped': [
            for (final n in ['One', 'Two']) {'FilePath': 'Stop$n.pdf'},
          ],
        }),
      );
    for (final n in ['One', 'Two']) {
      f.add(
        '{%DOCUMENTS_DIR%}/Stop$n.pdf',
        await fixturePdf(1, label: 'Stop $n'),
      );
    }
    final path = await f.write(await _dir.createTemp('fx'));
    Future<OtherAppResult> import({required int songs}) async {
      final backup = await openForScoreBackup(path, name: 'x', temp: _dir);
      var asked = 0;
      return backup.source!.run(
        const OtherAppChoices(
          parts: {OtherAppPart.scores, OtherAppPart.setlists},
        ),
        progress: (_) {},
        cancelled: () => ++asked > songs,
      );
    }

    Iterable<int> sizes() => [
      for (final l in Library.shared.setlists)
        if (l.name == 'Stopped') l.scoreIds.length,
    ];
    final stopped = await import(songs: 1);
    expect((stopped.scores, stopped.setlists), (1, 0));
    expect(stopped.notes[OtherAppNote.setlistsLater], 1);
    expect(sizes(), isEmpty);
    final whole = await import(songs: 2);
    expect((whole.scores, whole.setlists), (1, 1));
    expect(sizes(), [2]);
  });

  test('no composer is made up from a file name', () async {
    const file = 'Real Fakes - C Edition.pdf';
    final f = FsbFixture()
      ..add(
        'Archive.4sb',
        writeBplist({
          '$file|title': 'Real Fakes',
          '$file|bookmarks': [
            {'Title': 'Fake tune', 'First Page': 1, 'Last Page': 2},
          ],
        }),
      )
      ..add('{%DOCUMENTS_DIR%}/$file', await fixturePdf(2, label: 'Fakes'))
      // The list says nothing of this one: its name is all there is.
      ..add(
        '{%DOCUMENTS_DIR%}/Loose - Satie.pdf',
        await fixturePdf(1, label: 'Loose'),
      );
    final path = await f.write(await _dir.createTemp('fx'));
    final backup = await openForScoreBackup(path, name: 'x', temp: _dir);
    await backup.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}),
      progress: (_) {},
      cancelled: () => false,
    );
    String composerOf(String title) =>
        Library.shared.scores.singleWhere((s) => s.title == title).composer;
    expect(composerOf('Real Fakes'), '');
    expect(composerOf('Fake tune'), '');
    expect(composerOf('Loose - Satie'), 'Satie');
  });

  test('one PDF under two names is two scores, found again after', () async {
    final pdf = await fixturePdf(2, label: 'Twice');
    final path =
        await (FsbFixture()
              ..add(
                'A.4sb',
                writeBplist({
                  'Song.pdf|title': 'Song in C',
                  'Song 2.pdf|title': 'Song in D',
                  '&SYS;setlists': ['&SET;Copies'],
                  '&SET;Copies': ['Song 2.pdf', 'Third.pdf', 'Song.pdf'],
                }),
              )
              ..add('{%DOCUMENTS_DIR%}/Song.pdf', pdf)
              ..add('{%DOCUMENTS_DIR%}/Song 2.pdf', pdf)
              ..add('{%DOCUMENTS_DIR%}/Third.pdf', pdf))
            .write(await _dir.createTemp('fx'));
    Future<(OtherAppBackup, OtherAppResult)> run() async {
      final backup = await openForScoreBackup(path, name: 'x');
      final result = await backup.source!.run(
        OtherAppChoices(parts: OtherAppPart.values.toSet()),
        progress: (_) {},
        cancelled: () => false,
      );
      return (backup, result);
    }

    final (backup, result) = await run();
    expect(backup.missingFiles, 0);
    expect((result.scores, result.duplicates), (2, 0));
    final library = Library.shared;
    final gig = library.setlists.firstWhere((l) => l.name == 'Copies');
    // The third isn't in the list: it's the first by another name.
    expect(gig.scoreIds.map((id) => library.byId(id).title), [
      'Song in D',
      'Song in C',
      'Song in C',
    ]);

    final (_, again) = await run();
    expect((again.scores, again.duplicates), (0, 2));
    expect(library.byId(gig.scoreIds.first).title, 'Song in D');
  });
}
