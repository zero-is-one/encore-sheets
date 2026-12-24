import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_marks.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_model.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'msb_fixture.dart';

late Directory _dir;

void main() {
  setUpAll(() async {
    await pdfrxInitialize();
    _dir = await Directory.systemTemp.createTemp('msb_details_test');
    await AppStorage.init(dir: _dir);
  });

  tearDownAll(() async {
    try {
      await _dir.delete(recursive: true);
    } on FileSystemException {
      // Windows may hold the database open a moment longer.
    }
  });

  test('no composer is made up from a file name', () async {
    final f = MsbFixture(await _dir.createTemp('fx'));
    final book = await fixturePdf(2, label: 'Fakes');
    final one = f.song('Fake one');
    f.file(one, 'Fake Book - C Edition.pdf', bytes: book, pageOrder: '1');
    final two = f.song('Fake two');
    f.file(two, 'Fake Book - C Edition.pdf', pageOrder: '2');
    final whole = f.song('Whole');
    f.file(
      whole,
      'Whole - Something.pdf',
      bytes: await fixturePdf(1, label: 'Whole'),
    );
    final backup = await openMobileSheetsBackup(
      f.write(),
      name: 'x',
      temp: _dir,
    );
    await backup.source!.run(
      const OtherAppChoices(parts: {OtherAppPart.scores}),
      progress: (_) {},
      cancelled: () => false,
    );
    final library = Library.shared;
    for (final title in [
      'Fake one',
      'Fake two',
      'Whole',
      'Fake Book - C Edition',
    ]) {
      final s = library.scores.singleWhere((s) => s.title == title);
      expect(s.composer, '', reason: title);
    }
  });

  group('songs made of the same files', () {
    var run = 0;
    late Uint8List a;
    late Uint8List b;

    /// A backup of a song called each of [titles], all made of the same
    /// two files and with a bookmark named after its place.
    Future<String> backup(List<String> titles) async {
      final f = MsbFixture(await _dir.createTemp('fx'));
      for (final (i, title) in titles.indexed) {
        final song = f.song(title);
        f
          ..file(song, 'a.pdf', bytes: i == 0 ? a : null)
          ..file(song, 'b.pdf', bytes: i == 0 ? b : null)
          ..bookmark(song, 'Mark $i', 0);
      }
      return f.write();
    }

    Future<OtherAppResult> import(String path) async {
      final backup = await openMobileSheetsBackup(path, name: 'x', temp: _dir);
      final result = await backup.source!.run(
        const OtherAppChoices(
          parts: {OtherAppPart.scores, OtherAppPart.bookmarks},
        ),
        progress: (_) {},
        cancelled: () => false,
      );
      await backup.source!.dispose();
      return result;
    }

    /// The bookmarks of each score called one of [titles], in order.
    List<List<String>> marks(Set<String> titles) => [
      for (final s in Library.shared.scores)
        if (titles.contains(s.title))
          [for (final b in ScoreMarks.of(s.id).bookmarks) b.title],
    ];

    setUp(() async {
      run++;
      a = await fixturePdf(1, label: 'Same A$run');
      b = await fixturePdf(1, label: 'Same B$run');
    });

    for (final titles in [
      ['For Ann', 'For Bob'],
      ['Twin', 'Twin'],
    ]) {
      test('keep their own marks imported again: $titles', () async {
        final path = await backup(titles);
        expect((await import(path)).scores, 2);
        final was = marks(titles.toSet());
        expect(
          was,
          unorderedEquals([
            ['Mark 0'],
            ['Mark 1'],
          ]),
        );
        final again = await import(path);
        expect(again.scores, 0);
        expect(again.duplicates, 2);
        expect(marks(titles.toSet()), was);
      });
    }

    test('are not mixed when a backup has their ids swapped', () async {
      await import(await backup(['Swap one', 'Swap two']));
      expect(marks({'Swap one'}), [
        ['Mark 0'],
      ]);
      expect(marks({'Swap two'}), [
        ['Mark 1'],
      ]);
      // From another MobileSheets library, say.
      final swapped = await backup(['Swap two', 'Swap one']);
      expect((await import(swapped)).scores, 2);
      final one = [
        ['Mark 0'],
        ['Mark 1'],
      ];
      expect(marks({'Swap one'}), unorderedEquals(one));
      expect(marks({'Swap two'}), unorderedEquals(one));
      final again = await import(swapped);
      expect((again.scores, again.duplicates), (0, 2));
      expect(marks({'Swap one'}), unorderedEquals(one));
      expect(marks({'Swap two'}), unorderedEquals(one));
    });

    test('are found by id when one was renamed', () async {
      await import(await backup(['Name one', 'Name two']));
      final renamed = await import(await backup(['Name one', 'New name']));
      expect((renamed.scores, renamed.duplicates), (0, 2));
      expect(marks({'Name one'}), [
        ['Mark 0'],
      ]);
      expect(marks({'Name two'}), [
        ['Mark 1'],
      ]);
    });

    test('imported by an earlier version', () async {
      final path = await backup(['Old one', 'Old two']);
      await import(path);
      // It remembered the last one only.
      final doc = AppStorage.read('import-sources')!
        ..removeWhere(
          (k, _) =>
              k.contains(' id ') ||
              k.contains(' title ') ||
              RegExp(r' pdf .').hasMatch(k),
        );
      AppStorage.write('import-sources', doc);
      final first = await import(path);
      // The one not remembered comes in once more, and never again.
      expect((first.scores, first.duplicates), (1, 1));
      expect(marks({'Old two'}), [
        ['Mark 1'],
      ]);
      final second = await import(path);
      expect((second.scores, second.duplicates), (0, 2));
      expect(marks({'Old two'}), [
        ['Mark 1'],
      ]);
      expect(marks({'Old one'}), [
        ['Mark 0'],
        ['Mark 0'],
      ]);
    });
  });

  test('stopped part way, setlists wait for the whole import', () async {
    final f = MsbFixture(await _dir.createTemp('fx'));
    final songs = [
      for (final title in ['Stop one', 'Stop two']) f.song(title),
    ];
    for (final (i, song) in songs.indexed) {
      f.file(song, '$i.pdf', bytes: await fixturePdf(1, label: 'Stop $i'));
    }
    f.group('Setlists', 'SetlistSong', 'SetlistId', 'Stopped', songs);
    final path = f.write();
    Future<OtherAppResult> import({required int songs}) async {
      final backup = await openMobileSheetsBackup(path, name: 'x', temp: _dir);
      var asked = 0;
      final result = await backup.source!.run(
        const OtherAppChoices(
          parts: {OtherAppPart.scores, OtherAppPart.setlists},
        ),
        progress: (_) {},
        cancelled: () => ++asked > songs,
      );
      await backup.source!.dispose();
      return result;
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
    expect(whole.notes, isEmpty);
    expect(sizes(), [2]);
  });

  test('a layer hidden in MobileSheets comes in hidden', () async {
    final f = MsbFixture(await _dir.createTemp('fx'));
    final song = f.song('Layered');
    f.file(song, 'l.pdf', bytes: await fixturePdf(2, label: 'Layered'));
    final layers = [
      ('Fingerings', false, false),
      ('Bowings', false, true),
      ('Cues', true, true),
      // The one every score shares, and one this score already has.
      ('Layer 1', false, false),
      ('Mine', false, false),
    ];
    for (final (i, (name, first, second)) in layers.indexed) {
      for (final (page, visible) in [first, second].indexed) {
        f
          ..layer(song, page, name, index: i, visible: visible)
          ..draw(
            f.mark(song, page, 1, [1, 4, 2, 10, 10.0 + i, 20, 20], layer: i),
          );
      }
    }
    // Shown where it has nothing: still hidden.
    f.layer(song, 5, 'Fingerings');
    final path = f.write(name: 'layers.msb');
    Future<void> import(Set<OtherAppPart> parts) async {
      final backup = await openMobileSheetsBackup(path, name: 'x', temp: _dir);
      await backup.source!.run(
        OtherAppChoices(parts: parts),
        progress: (_) {},
        cancelled: () => false,
      );
      await backup.source!.dispose();
    }

    await import({OtherAppPart.scores});
    final score = Library.shared.scores.singleWhere(
      (s) => s.title == 'Layered',
    );
    final ink = ScoreInk.of(score.id)..addOwnLayer(AnnotationLayer('Mine'));
    await import({OtherAppPart.markings});
    expect(
      {for (final l in ink.ownLayers) l.name: l.visible},
      {'Fingerings': false, 'Bowings': true, 'Cues': true, 'Mine': true},
    );
    expect(ink.on(0), hasLength(5));
    expect(SharedLayers.all.single.visible, isTrue);
  });

  group('audio put on a score already here', () {
    const audio = MsAudio(
      id: 0,
      title: 'Track',
      path: 'track.mp3',
      loopStart: 1000,
      loopEnd: 2000,
    );
    const song = MsSong(id: 1, title: 'Song', tempo: 90);
    LibraryAudio track(int score) => AudioLibrary.shared.adopt(
      name: 'Track',
      file: 'audio/library/$score.mp3',
      length: Duration.zero,
      scores: {score},
    );
    Map<String, Object?> player(int score) =>
        (AppStorage.read('practice/$score')!['player']! as Map).cast();

    test('leaves the track it plays as it is', () {
      final t = track(901);
      final mine = {
        'speed': 0.7,
        'pitch': 2,
        'loopOn': true,
        'loopA': 5000,
        'loopB': 9000,
        'current': 'lib:${t.id}',
      };
      AppStorage.write('practice/901', {'player': mine});
      final other = AudioLibrary.shared.adopt(
        name: 'Other',
        file: 'audio/library/other.mp3',
        length: Duration.zero,
        scores: {901},
      );
      for (final id in [t.id, other.id]) {
        addPractice(song, 901, audioId: id, audio: audio, existing: true);
        expect(player(901), mine);
      }
      // What it has none of still comes.
      expect(
        (AppStorage.read('practice/901')!['metronome']! as Map)['bpm'],
        90,
      );
    });

    test('sets up its first one, without a loop left from another', () {
      final t = track(902);
      AppStorage.write('practice/902', {
        'player': {'loopA': 5000, 'loopB': 9000, 'current': 'lib:gone'},
      });
      addPractice(
        song,
        902,
        audioId: t.id,
        audio: const MsAudio(id: 0, title: 'Track', path: 'track.mp3'),
        existing: true,
      );
      expect(player(902)['current'], 'lib:${t.id}');
      expect(player(902), isNot(contains('loopA')));
    });
  });
}
