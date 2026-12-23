import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/practice_store.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/practice/tuning.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Different details of a score changed on two devices between syncs.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  String practice() => 'practice/${d.score.id}';

  /// Both devices with the same score; then [onA], synced, and [onB].
  Future<void> both({
    required void Function() onA,
    required void Function() onB,
    void Function()? first,
  }) async {
    await d.on('a');
    await d.import();
    first?.call();
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    onA();
    await d.sync();
    await d.on('b');
    onB();
  }

  Future<void> everywhere(void Function(String name) check) async {
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      final s = await d.sync();
      if (name == 'b') await AppStorage.flush();
      check(name);
      expect(s.failure, isNull);
    }
  }

  group('settings saved as they started out', () {
    void rename() =>
        d.lib.update(d.score.copyWith(title: 'New', composer: 'B'));

    test('are no edit, on any device\'s tuning', () async {
      await both(
        onA: rename,
        onB: () {
          Tuning.setLast(442);
          final t = PracticeTools(scoreId: d.score.id);
          PracticeStore.save(d.score.id, t);
          t.dispose();
        },
      );
      await everywhere((name) => expect(d.score.title, 'New', reason: name));
    });

    test('by an older version of the app neither, in the score\'s '
        'key', () async {
      final m = Metronome();
      addTearDown(m.dispose);
      await both(
        first: () => d.lib.update(d.score.copyWith(keySignature: 'D major')),
        onA: rename,
        onB: () => AppStorage.write(practice(), {
          'metronome': m.toJson(),
          'tuner': {'reference': 440, 'note': 2, 'octave': 4},
          'takes': <Object?>[],
        }),
      );
      await everywhere((name) => expect(d.score.title, 'New', reason: name));
    });
  });
}
