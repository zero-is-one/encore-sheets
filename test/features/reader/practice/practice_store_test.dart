import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/features/reader/practice/audio/piano_voices.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_controller.dart';
import 'package:encore_sheets/features/reader/practice/practice_store.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('practice_store_test');
    await AppStorage.init(dir: dir);
  });

  tearDown(() async {
    AppStorage.reset();
    await dir.delete(recursive: true);
  });

  test('metronome and tuner settings are kept with the score', () async {
    final a = PracticeTools(scoreId: 7, key: 'F major');
    expect(a.toneName, 'F4');
    a.metronome
      ..setBpm(66)
      ..setBeatsPerBar(3);
    a
      ..setReferencePitch(443)
      ..setToneNote(9);
    await AppStorage.flush();
    a.dispose();

    final b = PracticeTools(scoreId: 7, key: 'F major');
    addTearDown(b.dispose);
    expect(b.metronome.bpm, 66);
    expect(b.metronome.beatsPerBar, 3);
    expect(b.referencePitch, 443);
    // The saved tone wins over the key's tonic.
    expect(b.toneName, 'A4');

    // Another score keeps its own.
    final c = PracticeTools(scoreId: 8);
    addTearDown(c.dispose);
    expect(c.metronome.bpm, 120);
  });

  test("read-only storage keeps a take's file", () {
    final path = PracticeStore.newTakePath(7);
    File(path).writeAsBytesSync([0]);
    final take = (name: 'Take 1', length: Duration.zero, path: path);
    AppStorage.readOnly = true;
    PracticeStore.deleteTakeFile(take);
    expect(File(path).existsSync(), isTrue);
    AppStorage.readOnly = false;
    PracticeStore.deleteTakeFile(take);
    expect(File(path).existsSync(), isFalse);
  });

  test("a loop saved with no length isn't taken up", () {
    AppStorage.write('practice/13', {
      'player': {'loopA': 0, 'loopB': 0},
    });
    final a = PracticeTools(scoreId: 13);
    addTearDown(a.dispose);
    expect(a.track.looping, isFalse);
    expect(a.track.loopB, isNull);
  });

  test('a new score starts on the last tuning set', () async {
    final a = PracticeTools(scoreId: 11);
    expect(a.referencePitch, 440);
    a.setReferencePitch(442);
    final b = PracticeTools(scoreId: 12);
    expect(b.referencePitch, 442);
    // A score with its own keeps it.
    b.setReferencePitch(415);
    await AppStorage.flush();
    a.dispose();
    b.dispose();
    final again = PracticeTools(scoreId: 11);
    addTearDown(again.dispose);
    expect(again.referencePitch, 442);
  });

  test('the piano’s old tuning seeds new scores’', () {
    AppStorage.write('piano', {'a4': 443, 'labels': false});
    final a = PracticeTools(scoreId: 5);
    addTearDown(a.dispose);
    expect(a.referencePitch, 443);
  });

  test('the piano plays in the open score’s tuning', () {
    final t = PracticeTools(scoreId: 6);
    final piano = PianoController(voices: PianoVoices())..tuning = t;
    addTearDown(() {
      piano.tuning = null;
      t.dispose();
    });
    var changes = 0;
    piano.addListener(() => changes++);
    t.setReferencePitch(441);
    expect(piano.a4, 441);
    expect(changes, 1);
    // Setting it from the piano sets the score's.
    piano.setA4(444);
    expect(t.referencePitch, 444);
    // Other changes to the tools leave the piano alone.
    t.setToneOctave(5);
    expect(changes, 2);
  });

  /// Library track "Old name" on scores 1 and 2, both with saved settings.
  LibraryAudio onBoth() {
    AppStorage.file('audio/library/x.mp3')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0]);
    final item = AudioLibrary.shared.adopt(
      name: 'Old name',
      file: 'audio/library/x.mp3',
      length: const Duration(seconds: 60),
      scores: {1, 2},
    );
    for (final id in [1, 2]) {
      final t = PracticeTools(scoreId: id);
      t.metronome.setBpm(90);
      t.dispose();
    }
    return item;
  }

  test('audio settings are kept with the score', () async {
    onBoth();
    AudioLibrary.shared.attach(AudioLibrary.shared.items.single.id, 3);
    final a = PracticeTools(scoreId: 3);
    a.track
      ..setSpeed(0.5)
      ..setPitch(-2)
      ..setCents(15)
      ..setStayOnScore(true)
      ..setTurnPages(false)
      ..setLoopOn(false);
    final key = a.audio.sources.first.key;
    a.audio
      ..setVolume(key, 0.6)
      ..setInOrder(true);
    await AppStorage.flush();
    a.dispose();

    final b = PracticeTools(scoreId: 3);
    addTearDown(b.dispose);
    final t = b.track;
    expect((t.speed, t.pitch, t.cents), (0.5, -2, 15));
    expect(b.audio.volumeOf(key), 0.6);
    expect(b.audio.inOrder, isTrue);
    expect(t.stayOnScore, isTrue);
    expect(t.turnPages, isFalse);
    expect(t.loopOn, isFalse);
  });

  Map<Object?, Object?>? savedTrack(int id) =>
      AppStorage.read('practice/$id')!['track'] as Map?;

  test('a track renamed in one score keeps its name in the others', () {
    final item = onBoth();
    final a = PracticeTools(scoreId: 1);
    a.audio.rename(a.audio.sources.single, 'New name');
    a.dispose();
    expect(savedTrack(2)!['name'], 'New name');
    final b = PracticeTools(scoreId: 2);
    addTearDown(b.dispose);
    expect(b.audio.sources.single.name, 'New name');
    expect(item.name, 'New name');
  });

  test('a track put on another score is named there, as sync carries it', () {
    onBoth();
    // One opened before, one never.
    PracticeTools(scoreId: 3)
      ..track.setSpeed(0.8)
      ..metronome.setBpm(90)
      ..dispose();
    expect(savedTrack(3), isNull);
    final a = PracticeTools(scoreId: 1);
    a.audio.useWith(a.audio.sources.single, {2, 3, 4});
    a.dispose();
    final named = {
      for (final id in [3, 4]) id: savedTrack(id),
    };
    expect(named[3]!['path'], savedTrack(1)!['path']);
    expect(named[3]!['speed'], 0.8);
    expect(named[4]!['name'], 'Old name');
    // As opening the score would have saved it.
    PracticeTools(scoreId: 3)
      ..metronome.setBpm(100)
      ..dispose();
    expect(savedTrack(3), named[3]);
  });

  test('a track taken off another score stays off it', () {
    final item = onBoth();
    final next = AudioLibrary.shared.adopt(
      name: 'Next',
      file: 'audio/library/y.mp3',
      length: const Duration(seconds: 5),
      scores: {2},
    );
    final a = PracticeTools(scoreId: 1);
    a.audio.useWith(a.audio.sources.single, {1});
    a.dispose();
    expect(savedTrack(1)!['name'], 'Old name');
    // Its next track is the one sync carries now.
    expect(savedTrack(2)!['path'], next.file);
    final b = PracticeTools(scoreId: 2);
    addTearDown(b.dispose);
    expect([for (final s in b.audio.sources) s.name], ['Next']);
    expect(item.scores, {1});
  });

  test('settings and page turns from sync reach the open score', () {
    final item = onBoth();
    final t = PracticeTools(scoreId: 1);
    addTearDown(t.dispose);
    final doc = AppStorage.read('practice/1')!;
    AppStorage.write('practice/1', {
      ...doc,
      'track': {
        ...(doc['track']! as Map).cast<String, Object?>(),
        'name': 'From sync',
        'speed': 0.5,
        'pitch': 2,
        'cents': -5,
        'volume': 0.4,
        'turnPages': false,
        'cues': [
          {'page': 3, 'ms': 9000},
        ],
      },
    });
    t.reload();
    // The next save keeps them.
    t.metronome.setBpm(70);
    final saved = savedTrack(1)!;
    expect(
      [
        for (final k in ['speed', 'pitch', 'cents', 'volume', 'turnPages'])
          saved[k],
      ],
      [0.5, 2, -5, 0.4, false],
    );
    expect((saved['cues']! as List).single, {'page': 3, 'ms': 9000});
    expect(item.name, 'From sync');
    expect(savedTrack(2)!['name'], 'From sync');
  });

  group('Undo of a deleted take after its score closed', () {
    late VoidCallback undo;
    const seconds = Duration(seconds: 8);

    setUp(() {
      for (final n in [1, 2]) {
        AppStorage.file('audio/5/take_$n.m4a')
          ..createSync(recursive: true)
          ..writeAsBytesSync([0]);
      }
      AppStorage.write('practice/5', {
        'takes': [
          for (final n in [2, 1])
            {'name': 'Take $n', 'ms': 1000, 'path': 'audio/5/take_$n.m4a'},
        ],
      });
      final t = PracticeTools(scoreId: 5);
      undo = t.audio.removeFromScore(t.audio.sources.first, undoFor: seconds)!;
      t.dispose();
    });

    List<String> takes() {
      final t = PracticeTools(scoreId: 5);
      addTearDown(t.dispose);
      return [for (final take in t.audio.takes) take.name];
    }

    test('puts it back in the score opened again', () {
      final again = PracticeTools(scoreId: 5);
      undo();
      expect(again.audio.takes, hasLength(2));
      again.metronome.setBpm(77);
      again.dispose();
      expect(takes(), ['Take 2', 'Take 1']);
    });

    test('puts it back in what is saved for the score', () {
      undo();
      expect(takes(), ['Take 2', 'Take 1']);
    });
  });

  test('a linked track from before the library joins it', () async {
    final f = AppStorage.file('audio/4/track.mp3')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0]);
    AppStorage.write('practice/4', {
      'track': {
        'path': 'audio/4/track.mp3',
        'name': 'Accompaniment',
        'ms': 60000,
        'speed': 0.8,
        'pitch': 1,
        'cues': [
          {'page': 2, 'ms': 30000},
        ],
      },
    });
    final t = PracticeTools(scoreId: 4);
    addTearDown(t.dispose);
    final lib = AudioLibrary.shared;
    final item = lib.byFile('audio/4/track.mp3')!;
    expect(item.name, 'Accompaniment');
    expect(item.scores, {4});
    expect(t.audio.sources.single.libraryId, item.id);
    expect(t.track.speed, 0.8);
    expect(t.audio.cuesFor('lib:${item.id}').single.page, 2);
    expect(f.existsSync(), isTrue);

    // Saving writes it back as the score's track, the shape sync carries.
    t.track.setPitch(3);
    await AppStorage.flush();
    final saved = AppStorage.read('practice/4')!['track']! as Map;
    expect(saved['path'], 'audio/4/track.mp3');
    expect(saved['pitch'], 3);

    // On another score too, once added there.
    t.audio.useWith(t.audio.current!, {9});
    final other = PracticeTools(scoreId: 9);
    addTearDown(other.dispose);
    expect(other.audio.sources.single.name, 'Accompaniment');
  });

  test('a file picked after the score closed joins it all the same', () async {
    const channel = MethodChannel('plugins.flutter.io/file_selector');
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    final file = File('${dir.path}${Platform.pathSeparator}Accompaniment.mp3')
      ..writeAsBytesSync([0]);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final closed = PracticeTools(scoreId: 21);
    late PracticeTools open;
    messenger.setMockMethodCallHandler(channel, (_) async {
      closed.dispose();
      open = PracticeTools(scoreId: 21);
      return [file.path];
    });
    await closed.importAudio(fileTypeLabel: 'Audio');
    addTearDown(open.dispose);
    expect(open.audio.current?.name, 'Accompaniment');
    expect(closed.audio.current, isNull);
  });

  test('a take keeps its page turns when the library folder moves', () {
    final path = PracticeStore.newTakePath(21);
    File(path).writeAsBytesSync([1]);
    AppStorage.write('practice/21', {
      'takes': [
        {'name': 'Take 1', 'ms': 1000, 'path': AudioLibrary.relative(path)},
      ],
      // As older versions saved it, with the folder it was in then.
      'player': {
        'current':
            'take:/old/place/audio/21/${path.split(RegExp(r'[/\\]')).last}',
      },
      'cues': {
        'take:/old/place/audio/21/${path.split(RegExp(r'[/\\]')).last}': [
          {'page': 2, 'ms': 500},
        ],
      },
    });
    final t = PracticeTools(scoreId: 21);
    addTearDown(t.dispose);
    final key = ScoreAudio.takeKey(t.audio.takes.single);
    expect(key, isNot(contains(AppStorage.root!.path)));
    expect(t.audio.current?.key, key);
    expect(t.audio.cuesFor(key).single.page, 2);
  });

  group('A take whose file is still on its way', () {
    const late = 'audio/31/take_2.m4a';
    Map<String, Object?> doc() => AppStorage.read('practice/31')!;
    List<Object?> saved() => [
      for (final t in doc()['takes']! as List) (t as Map)['name'],
    ];

    setUp(() {
      AppStorage.file('audio/31/take_1.m4a')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0]);
      AppStorage.write('practice/31', {
        'takes': [
          {'name': 'Take 2', 'ms': 2000, 'path': late},
          {'name': 'Take 1', 'ms': 1000, 'path': 'audio/31/take_1.m4a'},
        ],
        'player': {'current': 'take:$late', 'loopA': 500, 'loopB': 1500},
        'cues': {
          'take:$late': [
            {'page': 2, 'ms': 700},
          ],
        },
      });
      PendingFiles.shared.replace([late]);
      addTearDown(() => PendingFiles.shared.replace(const []));
    });

    test('is kept with its page turns, and listed once it is here', () {
      final t = PracticeTools(scoreId: 31);
      addTearDown(t.dispose);
      List<String> listed() => [for (final s in t.audio.sources) s.name];
      expect(listed(), ['Take 1']);
      t.metronome.setBpm(77);
      expect(saved(), ['Take 2', 'Take 1']);
      expect((doc()['cues']! as Map).keys, ['take:$late']);

      AppStorage.file(late).writeAsBytesSync([0]);
      PendingFiles.shared.done(late);
      expect(listed(), ['Take 2', 'Take 1']);
      final take = t.audio.sources.first;
      expect(t.audio.cuesFor(take.key).single.page, 2);

      t.audio.removeFromScore(take);
      expect(saved(), ['Take 1']);
      expect(doc()['cues'], isEmpty);
    });

    test('leaves its loop off what loads instead', () {
      final t = PracticeTools(scoreId: 31);
      addTearDown(t.dispose);
      expect(t.track.name, 'Take 1');
      expect((t.track.loopA, t.track.loopB), (null, null));
    });
  });

  test('adding audio keeps the page turns the other learnt', () {
    final item = onBoth();
    final t = PracticeTools(scoreId: 1);
    addTearDown(t.dispose);
    t.track
      ..play()
      ..seek(const Duration(seconds: 9))
      ..addCue(2)
      ..pause();
    final next = AudioLibrary.shared.adopt(
      name: 'Next',
      file: 'audio/library/y.mp3',
      length: const Duration(seconds: 5),
      scores: {1},
    );
    t.audio.addFromLibrary([next.id]);
    expect(t.audio.sources.last.name, 'Next');
    expect(t.audio.cuesFor('lib:${item.id}').single.page, 2);
    expect(savedTrack(1)!['cues'], hasLength(1));
  });
}
