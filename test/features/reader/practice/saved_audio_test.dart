import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/features/reader/practice/practice_cues.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'player_fake.dart';

class _CountingPlayer extends FakePlayer {
  _CountingPlayer(super.length);

  int loads = 0;

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) {
    loads++;
    return super.setFilePath(filePath);
  }
}

/// What's saved of a score's audio, and what comes of it when it's opened
/// again or changed elsewhere.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('saved_audio_test');
    await AppStorage.init(dir: dir);
  });

  tearDown(() async {
    AppStorage.reset();
    await dir.delete(recursive: true);
  });

  Map<String, Object?> doc(int id) => AppStorage.read('practice/$id')!;

  group('page turns put back after their recording joined the library', () {
    const take = 'audio/7/take_1.m4a';
    const turns = [
      {'page': 2, 'ms': 500},
    ];
    setUp(() {
      AppStorage.file(take)
        ..createSync(recursive: true)
        ..writeAsBytesSync([0]);
    });

    /// They're put back by [json], and so is a turn learnt since taken off.
    void putBack(Map<String, Object?> json) {
      final t = PracticeTools(scoreId: 7);
      final s = t.audio.sources.single;
      final key = 'lib:${t.audio.saveToLibrary(s)}';
      void later() {
        t.audio.setCues({
          key: const [(page: 9, at: Duration(seconds: 9))],
        });
        t.metronome.setBpm(t.metronome.bpm + 1);
      }

      later();
      PracticeCues.restore(7, json);
      expect(t.audio.cuesFor(key).single.page, 2);
      later();
      t.dispose();
      PracticeCues.restore(7, json);
      expect((doc(7)['cues']! as Map)[key], turns);
      expect((doc(7)['track']! as Map)['cues'], turns);
    }

    test('of a take, wherever the library folder was', () {
      AppStorage.write('practice/7', {
        'takes': [
          {'name': 'Take', 'ms': 1000, 'path': take},
        ],
        'cues': {'take:$take': turns},
      });
      putBack(PracticeCues.toJson(7));
    });

    test('of a take as an older version kept them', () {
      AppStorage.write('practice/7', {
        'takes': [
          {'name': 'Take', 'ms': 1000, 'path': take},
        ],
      });
      putBack({r'take:C:\old\library\audio\7\take_1.m4a': turns});
    });

    test('of a take as an older version kept them, still a take', () {
      AppStorage.write('practice/7', {
        'takes': [
          {'name': 'Take', 'ms': 1000, 'path': take},
        ],
      });
      const old = {r'take:C:\old\library\audio\7\take_1.m4a': turns};
      PracticeCues.restore(7, old);
      for (var i = 0; i < 2; i++) {
        final t = PracticeTools(scoreId: 7);
        final key = t.audio.sources.single.key;
        expect(t.audio.cuesFor(key).single.page, 2);
        t.audio.setCues(const {});
        PracticeCues.restore(7, old);
        expect(t.audio.cuesFor(key).single.page, 2);
        t.dispose();
        expect((doc(7)['cues']! as Map)[key], turns);
      }
    });

    test('of a synced track not opened by then', () {
      AppStorage.write('practice/7', {
        'track': {'name': 'Track', 'ms': 1000, 'path': take, 'cues': turns},
      });
      final json = PracticeCues.toJson(7);
      // The name older versions of the app know.
      expect(json, {'track': turns});
      expect(PracticeCues.trackFile(7), take);
      // As before that's opened, too.
      PracticeCues.restore(7, const {});
      expect((doc(7)['track']! as Map)['cues'], isEmpty);
      PracticeCues.restore(7, json);
      expect((doc(7)['track']! as Map)['cues'], turns);
      putBack(json);
      // As kept by an older version.
      PracticeCues.restore(7, const {'track': turns});
      expect((doc(7)['track']! as Map)['cues'], turns);
    });
  });

  test("a synced track replaced since doesn't get the turns of the one "
      'before', () {
    AppStorage.write('practice/7', {
      'track': {'name': 'New', 'ms': 1000, 'path': 'audio/7/new.m4a'},
    });
    const turns = {
      'track': [
        {'page': 2, 'ms': 500},
      ],
    };
    PracticeCues.restore(7, turns, trackFile: 'audio/7/track.m4a');
    expect((doc(7)['track']! as Map)['cues'], isEmpty);
    PracticeCues.restore(7, turns, trackFile: 'audio/7/new.m4a');
    expect((doc(7)['track']! as Map)['cues'], turns['track']);
  });

  test('a volume synced while the score was closed is the one used', () {
    final item = AudioLibrary.shared.adopt(
      name: 'Track',
      file: 'audio/library/x.mp3',
      length: const Duration(seconds: 60),
      scores: {3},
    );
    final key = 'lib:${item.id}';
    for (final (was, now) in [(0.8, 0.3), (0.3, 1.0)]) {
      PracticeTools(scoreId: 3)
        ..audio.setVolume(key, was)
        ..dispose();
      final saved = doc(3);
      // As sync writes it: the rest is this device's own.
      AppStorage.write('practice/3', {
        ...saved,
        'track': {
          ...(saved['track']! as Map).cast<String, Object?>(),
          'volume': now,
        },
      });
      final t = PracticeTools(scoreId: 3);
      expect(t.audio.volumeOf(key), now);
      expect(t.track.steps.single.voices.single.volume, now);
      t.metronome.setBpm(t.metronome.bpm + 1);
      t.dispose();
      expect((doc(3)['track']! as Map)['volume'], now);
    }
  });

  test('a recording put back after its score closed is as it was', () {
    const takes = ['audio/5/take_1.m4a', 'audio/5/take_2.m4a'];
    const second = Duration(seconds: 1);
    for (final f in takes) {
      AppStorage.file(f)
        ..createSync(recursive: true)
        ..writeAsBytesSync([0]);
    }
    final track = AudioLibrary.shared.adopt(
      name: 'Track',
      file: 'audio/library/x.mp3',
      length: second * 60,
      scores: {5, 6},
    );
    // Undone with the score closed, and open again. The recording played
    // along with the track, or alone.
    for (final (open, alone) in [
      (false, false),
      (false, true),
      (true, false),
      (true, true),
    ]) {
      AppStorage.write('practice/5', {
        'takes': [
          for (final f in takes) {'name': f, 'ms': 30000, 'path': f},
        ],
      });
      final key = 'take:${takes.last}';
      final t = PracticeTools(scoreId: 5);
      final a = t.audio
        // Between the two others.
        ..moveSource(1, 2)
        ..starts[key] = second * 3
        ..setVolume(key, 0.4)
        ..setCues({
          key: [(page: 2, at: second)],
        });
      final take = a.sources[1];
      expect(take.key, key);
      alone ? a.playOnly(take) : a.toggleTick(take);
      a.player.makeLoop(second * 5, second * 9);
      a
        ..keepLoop('Passage')
        ..player.clearLoop();
      List<Object?> state(ScoreAudio a) => [
        [for (final s in a.sources) s.key],
        [for (final s in a.playing) s.key],
        a.volumeOf(key),
        a.starts[key],
        a.cuesFor(key),
        [for (final l in a.loopsHere) (l.name, l.keys.length, l.a, l.b)],
      ];
      final was = state(a);
      expect(was[1], alone ? [key] : ['lib:${track.id}', key]);
      final undo = a.removeFromScore(take, undoFor: second * 8)!;
      t.dispose();
      final again = open ? PracticeTools(scoreId: 5) : null;
      undo();
      if (again != null) {
        expect(state(again.audio), was);
        again.dispose();
      }
      final next = PracticeTools(scoreId: 5);
      expect(state(next.audio), was, reason: 'open: $open, alone: $alone');
      next.dispose();
    }
  });

  test('audio still on its way loads once its file is here', () async {
    const late = 'audio/library/late.mp3';
    const broken = 'audio/library/broken.mp3';
    PendingFiles.shared.replace([late, 'scores/1.pdf', 'scores/2.pdf']);
    addTearDown(() => PendingFiles.shared.replace(const []));
    AppStorage.file(broken)
      ..createSync(recursive: true)
      ..writeAsBytesSync([0]);
    final players = <String, _CountingPlayer>{};
    final a = ScoreAudio(
      scoreId: 5,
      library: AudioLibrary.shared,
      player: AudioTrack(
        testPlayer: (path) => players[AudioLibrary.relative(path)] =
            _CountingPlayer(const Duration(seconds: 60))..gone = true,
      ),
    );
    addTearDown(a.dispose);
    for (final file in [late, broken]) {
      final item = AudioLibrary.shared.adopt(
        name: file,
        file: file,
        length: const Duration(seconds: 60),
        scores: {5},
      );
      a.ticked.add('lib:${item.id}');
    }
    a.refresh();
    await pumpEventQueue();
    expect([for (final v in a.player.failed) v.name], [late, broken]);

    AppStorage.file(late).writeAsBytesSync([0]);
    players[late]!.gone = false;
    PendingFiles.shared.done(late);
    await pumpEventQueue();
    expect([for (final v in a.player.failed) v.name], [broken]);

    // One that can't be read isn't tried again for each file that comes.
    final tries = players[broken]!.loads;
    PendingFiles.shared
      ..done('scores/1.pdf')
      ..done('scores/2.pdf');
    await pumpEventQueue();
    expect((players[late]!.loads, players[broken]!.loads), (2, tries));
  });

  test('audio picked as the score closed is named for sync', () async {
    const channel = MethodChannel('plugins.flutter.io/file_selector');
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    final file = File('${dir.path}${Platform.pathSeparator}Accompaniment.mp3')
      ..writeAsBytesSync([0]);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final closed = PracticeTools(scoreId: 21);
    messenger.setMockMethodCallHandler(channel, (_) async {
      closed.dispose();
      return [file.path];
    });
    await closed.importAudio(fileTypeLabel: 'Audio');
    expect((doc(21)['track']! as Map)['name'], 'Accompaniment');
  });
}
