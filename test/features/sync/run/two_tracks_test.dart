import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Recordings put on one score on two devices between syncs.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  String practice() => 'practice/${d.score.id}';

  String? track() =>
      (AppStorage.read(practice())?['track'] as Map?)?['name'] as String?;

  List<String> onScore() => [
    for (final a in AudioLibrary.shared.onScore(d.score.id)) a.name,
  ];

  /// Recording [name] is all the score has. [listed]: the reader opened it.
  void record(String name, {bool listed = true}) {
    final audio = AudioLibrary.shared;
    for (final a in audio.onScore(d.score.id)) {
      audio.detach(a.id, d.score.id);
    }
    final file = listed
        ? 'audio/library/$name.m4a'
        : 'audio/${d.score.id}/track.m4a';
    AppStorage.file(file)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(name);
    if (listed) {
      audio.adopt(
        name: name,
        file: file,
        length: const Duration(seconds: 1),
        scores: {d.score.id},
      );
    }
    AppStorage.write(practice(), {
      'track': {
        'path': file,
        'name': name,
        'ms': 1000,
        'cues': [
          {'page': 2, 'ms': 500},
        ],
      },
    });
  }

  Future<void> onBoth() async {
    await d.on('a');
    await d.import();
    await d.sync();
    await d.on('b');
    await d.sync();
  }

  for (final listed in [true, false]) {
    test('the later is synced, the other stays on the score on its device'
        '${listed ? '' : ', also if it was never opened there'}', () async {
      await onBoth();
      record('Mine', listed: listed);
      await d.on('a');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      record('Theirs');
      await d.sync();
      await d.on('b');
      await d.sync();
      expect(track(), 'Theirs');
      expect(onScore(), contains('Mine'));
      final mine = AudioLibrary.shared.items.singleWhere(
        (a) => a.name == 'Mine',
      );
      expect(AppStorage.file(mine.file!).readAsStringSync(), 'Mine');

      // The reader has both, and saves no other as the one that's synced.
      final t = PracticeTools(scoreId: d.score.id);
      expect(t.audio.cuesFor('lib:${mine.id}'), hasLength(1));
      t.metronome.setBpm(90);
      t.dispose();
      expect(onScore(), unorderedEquals(['Mine', 'Theirs']));
      expect(track(), 'Theirs');
      await d.sync();
      await d.on('a');
      await d.sync();
      expect(track(), 'Theirs');
      expect(onScore(), ['Theirs']);
    });
  }

  test('one replaced by a device that knew it leaves the score', () async {
    await d.on('a');
    await d.import();
    record('Old');
    await d.sync();
    await d.on('b');
    await d.sync();
    PracticeTools(scoreId: d.score.id).dispose();
    expect(onScore(), ['Old']);
    await d.on('a');
    record('New');
    await d.sync();
    await d.on('b');
    await d.sync();
    expect(track(), 'New');
    expect(onScore(), isNot(contains('Old')));
  });
}
