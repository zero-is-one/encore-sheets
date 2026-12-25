import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/practice_cues.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

    test('of a synced track not opened by then', () {
      AppStorage.write('practice/7', {
        'track': {'name': 'Track', 'ms': 1000, 'path': take, 'cues': turns},
      });
      final json = PracticeCues.toJson(7);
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
