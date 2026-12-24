import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ink_fixtures.dart' show plan, sync;
import 'pages_test.dart' show book, fileOf, merged;
import 'planner_test.dart' show score, snap, t, twoWayNewest;

void main() {
  group('page turns learned while the track changes on another device', () {
    SideScore piece(Map<String, Object?>? track, int at) => score(
      'a',
      parts: {ScoreSection.audio: track},
      times: {ScoreSection.audio: at},
    );
    Map<String, Object?> take(
      String name, {
      int speed = 1,
      List<int> turns = const [],
    }) => {
      'name': name,
      'ms': 9,
      'speed': speed,
      'cues': [
        for (final p in turns) {'page': p, 'at': p},
      ],
      'file': FileRef(hash: name, size: 1).toJson(),
    };
    Object? audio(Snapshot s) =>
        s.scores['a']!.sections[ScoreSection.audio]!.data;

    Future<void> check(
      Map<String, Object?>? changed,
      Map<String, Object?>? expected, {
      AudioMode mode = AudioMode.transfer,
    }) async {
      final options = twoWayNewest.copyWith(audio: mode);
      final base = snap([
        piece(take('Old', turns: [2]), 1),
      ]);
      final memory = (await sync(base, base, options: options)).memory;
      final played = snap([
        piece(take('Old', turns: [2, 3]), 9),
      ]);
      final one = snap([piece(changed, 5)]);
      for (final (a, b) in [(one, played), (played, one)]) {
        final r = await sync(a, b, options: options, memory: memory);
        for (final s in [r.here, r.there]) {
          expect(audio(s), expected);
        }
        final again = await plan(
          r.here,
          r.there,
          options: options,
          memory: r.memory,
        );
        expect(again.changes, 0);
      }
    }

    test('are kept with what changed of it', () async {
      final expected = take('Old', speed: 2, turns: [2, 3]);
      final slower = take('Old', speed: 2, turns: [2]);
      await check(slower, expected);
      await check(slower, expected, mode: AudioMode.noTransfer);
    });

    test("don't bring it back when it was replaced or taken off", () async {
      await check(take('New'), take('New'));
      await check(null, null);
    });
  });

  test('page turns of the audio go with the pages they turn to', () async {
    SideScore playing(
      SideScore s,
      int at, {
      int page = 1,
      String track = 'T',
    }) => s.copyWith(
      sections: {
        ...s.sections,
        ScoreSection.audio: SectionValue(
          at: t(at),
          data: {
            'name': track,
            'ms': 9,
            'speed': at,
            'cues': [
              {'page': page, 'at': 5},
            ],
          },
        ),
      },
    );
    Map<Object?, Object?> audio(Snapshot s) =>
        s.scores['a']!.sections[ScoreSection.audio]!.data! as Map;

    final r = await merged(
      [playing(book('new', pages: 3), 3, page: 2)],
      [playing(book('old'), 9)],
    );
    for (final s in [r.here, r.there]) {
      expect(fileOf(s), 'new');
      expect(audio(s)['speed'], 9);
      expect(audio(s)['cues'], [
        {'page': 2, 'at': 5},
      ]);
    }
    expect((await Planner(r.here, r.there, twoWayNewest).run()).changes, 0);

    // Another track, only heard with the old pages.
    final other = await merged(
      [playing(book('new', pages: 3), 3, page: 2)],
      [playing(book('old'), 9, track: 'Other')],
    );
    for (final s in [other.here, other.there]) {
      expect(audio(s)['name'], 'Other');
      expect(audio(s)['cues'], isEmpty);
    }
  });
}
