import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_store.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/practice/tuning.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:flutter/painting.dart' show Color;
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

  void rename() =>
        d.lib.update(d.score.copyWith(title: 'New', composer: 'B'));

  group('settings saved as they started out', () {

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

  test('a page zoomed is no edit', () async {
    await both(
      onA: () {
        rename();
        ScoreMarks.of(d.score.id)
          ..bookmarks.add(Bookmark(title: 'Coda', start: 2, color: const Color(0xFF884422)))
          ..changed();
      },
      onB: () => ScoreMarks.of(d.score.id)
        ..zooms[1] = const PageZoom(1.5, 0, 0)
        ..saveMarks(),
    );
    final edited = d.score.editedAt(ScoreSection.details);
    await AppStorage.flush();
    expect(d.score.editedAt(ScoreSection.details), edited);
    await everywhere((name) {
      expect(d.score.title, 'New', reason: name);
      expect(ScoreMarks.of(d.score.id).bookmarks, hasLength(1));
    });
    // Nor anything to sync.
    ScoreMarks.of(d.score.id)
      ..zooms[2] = const PageZoom(2, 0, 0)
      ..saveMarks();
    final s = await d.sync();
    expect(s.report, (here: 0, there: 0, kept: 0));
  });

  test('a new tempo leaves the title and marks of another device', () async {
    await both(
      onA: rename,
      onB: () => AppStorage.write(practice(), {
        'metronome': {'bpm': 90},
      }),
    );
    await everywhere((name) {
      expect(d.score.title, 'New', reason: name);
      final saved = AppStorage.read(practice())!['metronome']! as Map;
      expect(saved['bpm'], 90, reason: name);
    });
  });
}
