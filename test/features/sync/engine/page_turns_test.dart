import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pages_test.dart' show book, fileOf, merged;
import 'planner_test.dart' show t, twoWayNewest;

void main() {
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
