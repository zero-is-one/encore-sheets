import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_db.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_file.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_ink.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_ink_convert.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_model.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_plan.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/shared_layers.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'msb_fixture.dart';

late Directory _dir;

/// A backup with a song that's a PDF of its own, two songs sharing a
/// book, a song made of two files, and one whose file isn't there.
Future<String> _library({int version = 5}) async {
  final f = MsbFixture(await _dir.createTemp('fx'));
  final waltz = f.song('Waltz', keywords: 'dance, slow', stars: 4);
  f.file(waltz, '/sdcard/Sheets/waltz.pdf', bytes: await fixturePdf(2));
  final book = await fixturePdf(4, label: 'Book');
  final reel = f.song('Reel');
  f.file(reel, 'book.pdf', bytes: book, pageOrder: '1-2');
  final jig = f.song('Jig');
  f.file(jig, 'book.pdf', pageOrder: '3-4');
  final medley = f.song('Medley');
  f.file(medley, 'a.pdf', bytes: await fixturePdf(1, label: 'A'));
  f.file(
    medley,
    'b.pdf',
    bytes: await fixturePdf(2, label: 'B'),
    pageOrder: '2,1',
  );
  final gone = f.song('Gone');
  f.file(gone, 'gone.pdf');
  f.group('Setlists', 'SetlistSong', 'SetlistId', 'Friday', [jig, waltz, gone]);
  f.group('Collections', 'CollectionSong', 'CollectionId', 'Irish', [
    reel,
    jig,
  ]);
  f.field('Genres', 'Type', 'GenresSongs', 'GenreId', waltz, 'Classical');
  f.field('Composer', 'Name', 'ComposerSongs', 'ComposerId', waltz, 'Strauss');
  f.field('Artists', 'Name', 'ArtistsSongs', 'ArtistId', reel, 'The Band');
  f.bookmark(waltz, 'Trio', 1);
  f.crop(waltz, 0, [0, 0, 600, 780]);
  f.crop(reel, 0, [10, 20, 602, 772]);
  // Ink on the waltz: a pen stroke, a red text box, a flat, an unknown
  // stamp, and a mark past its last page.
  f.draw(f.mark(waltz, 0, 1, [1, 6, 2, 100, 100, 150, 120, 200, 100]));
  f.text(f.mark(waltz, 0, 0, [50, 60, 200, 90, 55, 80]), 'Watch!');
  f.stamp(f.mark(waltz, 1, 3, [300, 300]), symbol: 'b');
  f.stamp(f.mark(waltz, 1, 3, [320, 300]), symbol: 'Z');
  f.draw(f.mark(waltz, 5, 1, [1, 4, 2, 10, 10, 20, 20]));
  // On the book's second song: a highlighter box.
  f.draw(f.mark(jig, 1, 2, [100, 100, 300, 150]), color: -256, mode: 1);
  f.layer(jig, 1, 'Bowings');
  return f.write(version: version);
}

void main() {
  setUpAll(() async {
    await pdfrxInitialize();
    _dir = await Directory.systemTemp.createTemp('msb_test');
    await AppStorage.init(dir: _dir);
  });

  tearDownAll(() async {
    try {
      await _dir.delete(recursive: true);
    } on FileSystemException {
      // Windows may hold the database open a moment longer.
    }
  });

  test('page orders expand to 0-based pages', () {
    expect(expandPageOrder(''), isNull);
    expect(expandPageOrder('1-3,5'), [0, 1, 2, 4]);
    expect(expandPageOrder('3-1'), [2, 1, 0]);
    expect(expandPageOrder('2--4'), [1, 2, 3]);
    expect(expandPageOrder('x,2'), [1]);
  });

  for (final version in [1, 2, 3, 4, 5]) {
    test('indexes a version $version backup', () async {
      final path = await _library(version: version);
      late MsbDatabase db;
      final index = await indexMsb(
        path,
        databasePath: '${(await _dir.createTemp('db')).path}/l.db',
        openDatabase: (p) async => (db = MsbDatabase.open(p)).slotsOf,
      );
      final ms = db.read();
      expect(index.version, version);
      expect(ms.songs.map((s) => s.title), [
        'Waltz',
        'Reel',
        'Jig',
        'Medley',
        'Gone',
      ]);
      final jig = ms.songs[2];
      final reel = ms.songs[1];
      // The book is stored once; the second song points back at it.
      expect(
        index.files[jig.files.single.id]!.offset,
        index.files[reel.files.single.id]!.offset,
      );
      expect(index.missingFiles, {ms.songs[4].files.single.id});
      expect(index.storageDir, version >= 3 ? '/sdcard/Sheets' : '');
      expect(ms.setlists.single.name, 'Friday');
      expect(ms.songs.first.values(MsField.composer), ['Strauss']);
      db.close();
    });
  }

  test('reads each kind of mark', () async {
    final path = await _library();
    late MsbDatabase db;
    await indexMsb(
      path,
      databasePath: '${(await _dir.createTemp('db')).path}/l.db',
      openDatabase: (p) async => (db = MsbDatabase.open(p)).slotsOf,
    );
    final read = readMarks(db, 1);
    expect(read.marks.whereType<MsStroke>(), hasLength(2));
    final text = read.marks.whereType<MsText>().single;
    expect(text.text, 'Watch!');
    expect(text.bold, isTrue);
    expect(read.marks.whereType<MsStamp>().map((s) => s.symbol), ['b', 'Z']);
    db.close();
  });

  test('plans: whole PDFs, items of a shared book, built PDFs', () {
    const book = (blob: MsbBlob(0, 1), sha: 'book', pages: 4);
    const solo = (blob: MsbBlob(1, 1), sha: 'solo', pages: 3);
    MsSong song(
      String order, {
      int file = 1,
      Map<int, MsCrop> crops = const {},
    }) => MsSong(
      id: 1,
      title: 't',
      files: [MsFile(id: file, path: 'x.pdf', pageOrder: order)],
      crops: crops,
    );
    final stored = {1: book, 2: solo};
    final users = {'book': 2, 'solo': 1};
    expect(planSong(song('2-3'), stored, users), isA<MsItem>());
    expect(planSong(song('1-2,4'), stored, users), isA<MsBuilt>());
    expect(planSong(song('', file: 2), stored, users), isA<MsWhole>());
    expect(planSong(song('1-2', file: 2), stored, users), isA<MsBuilt>());
    expect(
      planSong(
        song('', file: 2, crops: {0: const MsCrop(0, 0, 0, 0, 90)}),
        stored,
        users,
      ),
      isA<MsBuilt>(),
    );
    expect(planSong(song('', file: 3), stored, users), isA<MsMissing>());
  });

  test('marks land in page fractions, past the crop', () {
    const frame = (width: 600.0, height: 800.0, left: 60.0, top: 80.0);
    const stroke = MsStroke(
      page: 0,
      layer: 0,
      alpha: 1,
      paths: [
        (width: 3, points: [(x: 0.0, y: 0.0), (x: 60.0, y: 80.0)]),
      ],
      color: -16777216,
    );
    final ink = convertMark(stroke, frame, layer: 0).single;
    expect(ink.kind, InkKind.pen);
    expect(ink.points.first, const Offset(0.1, 0.1));
    expect(ink.points.last, const Offset(0.2, 0.2));
    expect(ink.width, closeTo(4, 1e-9)); // 3 of 600 → 4 of 800

    var skipped = 0;
    const unknown = MsStamp(
      page: 0,
      layer: 0,
      alpha: 1,
      x: 0,
      y: 0,
      size: 12,
      symbol: '?',
      font: 1,
    );
    expect(
      convertMark(unknown, frame, layer: 0, skipped: (_) => skipped++),
      isEmpty,
    );
    expect(skipped, 1);
  });

  test('imports the library, then finds it all on a second run', () async {
    final path = await _library();
    final backup = await openMobileSheetsBackup(
      path,
      name: 'Fixture',
      temp: _dir,
    );
    expect(backup.count(OtherAppPart.scores), 4);
    expect(backup.missingFiles, 1);
    expect(backup.collections, 1);
    expect(backup.duplicates, 0);

    final result = await backup.source!.run(
      OtherAppChoices(
        parts: OtherAppPart.values.toSet(),
        collectionsAs: CollectionsAs.tags,
      ),
      progress: (_) {},
      cancelled: () => false,
    );
    await backup.source!.dispose();
    expect(result.scores, 4);
    expect(result.setlists, 1);
    expect(result.missing, 1);
    expect(result.notes[OtherAppNote.orphanMarks], 1);
    expect(result.notes[OtherAppNote.unknownStamps], 1);

    final lib = Library.shared;
    Score byTitle(String t) => lib.scores.firstWhere((s) => s.title == t);
    final waltz = byTitle('Waltz');
    expect(waltz.isItem, isFalse);
    expect(waltz.pages, 2);
    expect(waltz.composer, 'Strauss');
    expect(waltz.era, 'Classical');
    expect(waltz.rating, 4);
    expect(waltz.tags, containsAll(['dance', 'slow']));

    final reel = byTitle('Reel');
    final jig = byTitle('Jig');
    expect(reel.isItem, isTrue);
    expect(jig.parent, reel.parent);
    expect((reel.from, reel.to), (0, 1));
    expect((jig.from, jig.to), (2, 3));
    expect(jig.tags, contains('Irish'));
    final artist = lib
        .categoriesOf(lib.libraries.first.uid)
        .firstWhere((c) => c.name == 'Artist');
    expect(reel.valuesIn(artist.uid), ['The Band']);

    final medley = byTitle('Medley');
    expect(medley.isItem, isFalse);
    expect(medley.pages, 3);

    final friday = lib.setlists.firstWhere((l) => l.name == 'Friday');
    expect(friday.scoreIds, [jig.id, waltz.id]);

    final marks = ScoreMarks.of(waltz.id);
    expect(marks.bookmarks.single.title, 'Trio');
    expect(marks.bookmarks.single.start, 1);
    expect(marks.crops[0]!.bottom, closeTo(780 / 792, 1e-6));

    final ink = ScoreInk.of(waltz.id);
    expect(ink.on(0).map((i) => i.kind), [InkKind.pen, InkKind.text]);
    expect(ink.on(1).single.text, 'smufl:accidentalFlat');
    expect(ink.on(0)[1].color, const Color(0xFFFF0000));
    final jigInk = ScoreInk.of(jig.id);
    final box = jigInk.on(1).single;
    // A named MobileSheets layer belongs to its song's score alone.
    expect(jigInk.ownLayers.single.name, 'Bowings');
    expect(box.layer, jigInk.ownLayers.single.id);
    expect(SharedLayers.all, hasLength(1));
    expect(ink.ownLayers, isEmpty);
    expect(box.kind, InkKind.highlighter);
    expect(box.style.box, isTrue);

    // Again: everything is found, nothing is added.
    final again = await openMobileSheetsBackup(
      path,
      name: 'Fixture',
      temp: _dir,
    );
    expect(again.duplicates, 4);
    final before = lib.scores.length;
    final second = await again.source!.run(
      const OtherAppChoices(
        parts: {OtherAppPart.scores, OtherAppPart.setlists},
      ),
      progress: (_) {},
      cancelled: () => false,
    );
    await again.source!.dispose();
    expect(second.scores, 0);
    expect(second.duplicates, 4);
    expect(lib.scores.length, before);
    // The copies still join the setlists.
    expect(lib.setlists.where((l) => l.name == 'Friday'), hasLength(2));
  });

  test('with Scores off, parts go onto the scores already here', () async {
    final f = MsbFixture(await _dir.createTemp('fx'));
    final nocturne = f.song('Nocturne');
    f.file(nocturne, 'n.pdf', bytes: await fixturePdf(2, label: 'Nocturne'));
    f.bookmark(nocturne, 'Coda', 1);
    f.draw(f.mark(nocturne, 0, 1, [1, 4, 2, 100, 100, 150, 120]));
    f.text(f.mark(nocturne, 1, 0, [50, 60, 200, 90, 55, 80]), 'Rubato');
    f.field('Composer', 'Name', 'ComposerSongs', 'ComposerId', nocturne, 'X');
    final mazurka = f.song('Mazurka');
    f.file(mazurka, 'm.pdf', bytes: await fixturePdf(2, label: 'Mazurka'));
    f.bookmark(mazurka, 'Trio', 1);
    f.draw(f.mark(mazurka, 0, 1, [1, 4, 2, 10, 10, 20, 20]));
    final polka = f.song('Polka');
    f.file(polka, 'p.pdf', bytes: await fixturePdf(1, label: 'Polka'));
    f.bookmark(polka, 'Fine', 0);
    final path = f.write(name: 'parts.msb');

    Future<OtherAppResult> run(OtherAppChoices choices) async {
      final backup = await openMobileSheetsBackup(
        path,
        name: 'Parts',
        temp: _dir,
      );
      final r = await backup.source!.run(
        choices,
        progress: (_) {},
        cancelled: () => false,
      );
      await backup.source!.dispose();
      return r;
    }

    // First only the files, and not the polka.
    final first = await run(
      const OtherAppChoices(
        parts: {OtherAppPart.scores},
        skipTitles: {'Polka'},
      ),
    );
    expect(first.scores, 2);
    final lib = Library.shared;
    Score byTitle(String t) => lib.scores.firstWhere((s) => s.title == t);
    final n = byTitle('Nocturne');
    expect(ScoreInk.of(n.id).on(0), isEmpty);
    expect(ScoreMarks.of(n.id).bookmarks, isEmpty);
    // The mazurka's PDF has since lost a page here.
    final m = byTitle('Mazurka');
    lib.update(m.copyWith(pages: 1));
    lib.update(n.copyWith(composer: 'Mine'));
    final before = lib.scores.length;

    const parts = OtherAppChoices(
      parts: {
        OtherAppPart.markings,
        OtherAppPart.bookmarks,
        OtherAppPart.categories,
      },
    );
    final second = await run(parts);
    expect(second.scores, 0);
    expect(second.duplicates, 2);
    expect(second.addedTo, 2);
    expect(second.notes[OtherAppNote.notInLibrary], 1);
    expect(second.notes[OtherAppNote.pagesDiffer], 1);
    expect(lib.scores.length, before);
    expect(ScoreMarks.of(n.id).bookmarks.single.title, 'Coda');
    expect(ScoreInk.of(n.id).on(0).single.kind, InkKind.pen);
    expect(ScoreInk.of(n.id).on(1).single.text, 'Rubato');
    // Its own composer stays.
    expect(lib.byId(n.id).composer, 'Mine');
    // Wrong number of pages: nothing drawn on the mazurka.
    expect(ScoreInk.of(m.id).on(0), isEmpty);
    expect(ScoreMarks.of(m.id).bookmarks, isEmpty);

    // Again: nothing is doubled.
    final third = await run(parts);
    expect(third.addedTo, 2);
    expect(ScoreMarks.of(n.id).bookmarks, hasLength(1));
    expect(ScoreInk.of(n.id).on(0), hasLength(1));
    expect(ScoreInk.of(n.id).on(1), hasLength(1));
  });

  test('stopping keeps what was imported', () async {
    final path = await _library();
    final backup = await openMobileSheetsBackup(
      path,
      name: 'Fixture',
      temp: _dir,
    );
    var calls = 0;
    final result = await backup.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}),
      progress: (_) {},
      cancelled: () => ++calls > 1,
    );
    await backup.source!.dispose();
    expect(result.cancelled, isTrue);
    expect(result.scores + result.duplicates, 1);
  });

  test('refuses files that are not backups', () async {
    final f = File('${_dir.path}/not.msb')..writeAsBytesSync(Uint8List(64));
    await expectLater(
      openMobileSheetsBackup(f.path, name: 'not', temp: _dir),
      throwsA(isA<MsbFormatException>()),
    );
  });

  test('pictures, tune books and PDFs that don’t open', () async {
    final f = MsbFixture(await _dir.createTemp('fx'));
    final photo = f.song('Photo');
    f
      ..file(
        photo,
        'photo.png',
        type: MsFileType.image.code,
        bytes: img.encodePng(img.Image(width: 900, height: 1200)),
      )
      // In the picture's pixels: from its middle to its right edge.
      ..draw(f.mark(photo, 0, 1, [1, 4, 2, 450, 600, 900, 600]));
    final tune = f.song('Tune');
    f.file(
      tune,
      'tune.abc',
      type: MsFileType.abc.code,
      bytes: utf8.encode('X:1\nT:Tune\nM:4/4\nK:C\nC2 E2 G2 c2|]\n'),
    );
    final locked = f.song('Locked');
    f.file(locked, 'locked.pdf', bytes: lockedPdf());
    final damaged = f.song('Damaged');
    f.file(damaged, 'damaged.pdf', bytes: utf8.encode('%PDF-1.4 no more'));

    final library = Library.shared;
    final had = {for (final s in library.scores) s.id};
    final b = await openMobileSheetsBackup(f.write(), name: 'x', temp: _dir);
    final result = await b.source!.run(
      OtherAppChoices(parts: OtherAppPart.values.toSet()),
      progress: (_) {},
      cancelled: () => false,
    );
    final made = [
      for (final s in library.scores)
        if (!had.contains(s.id)) s,
    ];
    expect(made.map((s) => s.title), unorderedEquals(['Photo', 'Tune']));
    expect(result.notes[OtherAppNote.locked], 1);
    expect(result.notes[OtherAppNote.unreadFiles], 1);
    final id = made.firstWhere((s) => s.title == 'Photo').id;
    final line = ScoreInk.of(id).on(0).single;
    expect(line.points.first.dx, closeTo(0.5, 0.01));
    expect(line.points.first.dy, closeTo(0.5, 0.01));
    expect(line.points.last.dx, closeTo(1, 0.01));
  });

  test('a track with an odd name comes in, the song keeps its place', () async {
    final f = MsbFixture(await _dir.createTemp('fx'));
    final a = f.song('Asks');
    f
      ..file(a, 'asks.pdf', bytes: await fixturePdf(1, label: 'Asks'))
      ..audio(a, '/x/What now?.mp3', Uint8List(500));
    final b = f.song('Follows');
    f.file(b, 'follows.pdf', bytes: await fixturePdf(1, label: 'Follows'));
    f.group('Setlists', 'SetlistSong', 'SetlistId', 'Odd gig', [a, b]);
    final backup = await openMobileSheetsBackup(
      f.write(),
      name: 'x',
      temp: _dir,
    );
    await backup.source!.run(
      OtherAppChoices(parts: OtherAppPart.values.toSet()),
      progress: (_) {},
      cancelled: () => false,
    );
    final library = Library.shared;
    final gig = library.setlists.firstWhere((l) => l.name == 'Odd gig');
    expect(gig.scoreIds.map((id) => library.byId(id).title), [
      'Asks',
      'Follows',
    ]);
    final track = AudioLibrary.shared.items.singleWhere(
      (t) => t.scores.contains(gig.scoreIds.first),
    );
    expect(track.name, 'What now?');
  });

  test('a filled ellipse is one shape, filled inside its outline', () {
    final items = convertMark(
      const MsShape(
        page: 0,
        layer: 0,
        alpha: 0.5,
        kind: MsShapeKind.ellipse,
        points: [(x: 100, y: 100), (x: 300, y: 140)],
        color: 0xFF0000FF,
        width: 2,
        fill: 0xFFFF0000,
      ),
      (width: 612, height: 792, left: 0, top: 0),
      layer: 0,
    );
    final i = items.single;
    expect(i.isFilledShape, isTrue);
    expect(i.style.fill!.a, closeTo(0.5, 0.01));
    expect(i.width, lessThan(3));
  });
}
