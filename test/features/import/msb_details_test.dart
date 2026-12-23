import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_marks.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_model.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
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
