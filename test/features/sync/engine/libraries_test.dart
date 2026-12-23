import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/plan_filter.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ink_fixtures.dart';
import 'planner_test.dart' show score, t, twoWayNewest;

/// The name and categories of a library, changed on both sides.
Map<String, Object?> category(
  String uid,
  String name,
  List<String> values, {
  int color = 0,
}) => {'uid': uid, 'name': name, 'color': color, 'values': values};

SideGroup library(
  int day, {
  String name = '',
  List<Map<String, Object?>> categories = const [],
}) => SideGroup(
  uid: 'M',
  name: name,
  at: t(day),
  data: {'name': name, if (categories.isNotEmpty) 'categories': categories},
);

/// A library with score "a", which has [values].
Snapshot side(
  SideGroup l, {
  Map<String, List<String>>? values,
  int edited = 1,
}) => Snapshot(
  libraries: {'M': l},
  scores: {
    'a': score(
      'a',
      times: {ScoreSection.details: edited},
      parts: {
        ScoreSection.details: {'title': 'Piece', 'categories': ?values},
      },
    ),
  },
);

Map<String, Object?> data(Snapshot s) => s.libraries['M']!.data;
Map<String, List<String>> listed(Snapshot s) => {
  for (final c in (data(s)['categories'] as List?) ?? const [])
    (c as Map)['uid'] as String: (c['values'] as List).cast(),
};
Object? valuesOn(Snapshot s) =>
    (s.scores['a']!.sections[ScoreSection.details]!.data! as Map)['categories'];

void main() {
  final instrument = category('i', 'Instrument', ['Piano', 'Violin']);

  test(
    'a library named on one side keeps the categories of the other',
    () async {
      for (final (named, sorted) in [(2, 5), (5, 2)]) {
        final r = await sync(
          side(library(sorted, categories: [instrument])),
          side(library(named, name: 'Band')),
        );
        for (final s in [r.here, r.there]) {
          expect(data(s)['name'], 'Band');
          expect(listed(s).keys, ['i']);
        }
        expect((await plan(r.here, r.there, memory: r.memory)).changes, 0);
      }
    },
  );

  test('categories and values added on both sides are all kept', () async {
    final base = side(library(1, categories: [instrument]));
    final memory = (await sync(base, base)).memory;
    final here = side(
      library(
        9,
        categories: [
          category('i', 'Instrument', ['Piano', 'Violin', 'Tuba']),
          category('x', 'Age', ['Kids']),
        ],
      ),
    );
    final there = side(
      library(
        5,
        categories: [
          category('i', 'Instrument', ['Piano', 'Violin', 'Harp']),
          category('y', 'Mood', ['Calm']),
        ],
      ),
    );
    for (final m in [memory, null]) {
      final r = await sync(here, there, memory: m);
      for (final s in [r.here, r.there]) {
        expect(listed(s), {
          'i': ['Piano', 'Violin', 'Tuba', 'Harp'],
          'x': ['Kids'],
          'y': ['Calm'],
        });
      }
      expect((await plan(r.here, r.there, memory: r.memory)).changes, 0);
    }
  });

  test('what was deleted since the last sync stays deleted', () async {
    final mood = category('y', 'Mood', ['Calm']);
    final base = side(library(1, categories: [instrument, mood]));
    final memory = (await sync(base, base)).memory;
    final here = side(
      library(
        2,
        categories: [
          category('i', 'Instrument', ['Piano']),
        ],
      ),
    );
    final there = side(
      library(9, name: 'Band', categories: [instrument, mood]),
    );
    // Also by what an older version of the app remembers.
    final whole = SyncMemory(
      scores: memory.scores,
      groups: {
        for (final e in memory.groups.entries)
          if ('/'.allMatches(e.key).length == 1) e.key: e.value,
      },
    );
    final r = await sync(here, there, memory: memory);
    for (final s in [r.here, r.there]) {
      expect(listed(s), {
        'i': ['Piano'],
      });
      expect(data(s)['name'], 'Band');
    }
    final one = await sync(here, base, memory: whole);
    expect(listed(one.there).keys, ['i']);
  });

  group('categories both sides gave the same name', () {
    final here = side(
      library(
        5,
        categories: [
          category('z', 'instrument', ['Harp']),
        ],
      ),
      values: {
        'z': ['Harp'],
      },
      edited: 5,
    );
    Snapshot there([Map<String, List<String>>? values]) =>
        side(library(2, categories: [instrument]), values: values);

    test('are one at the first sync, on their scores too', () async {
      final r = await sync(here, there());
      for (final s in [r.here, r.there]) {
        expect(listed(s), {
          'i': ['Harp', 'Piano', 'Violin'],
        });
      }
      expect(valuesOn(r.here), {
        'i': ['Harp'],
      });
      expect((await plan(r.here, r.there, memory: r.memory)).changes, 0);
    });

    test('stay apart when several could be the one', () async {
      final two = side(
        library(
          2,
          categories: [
            instrument,
            category('j', 'Instrument', ['Oboe']),
          ],
        ),
      );
      final r = await sync(here, two);
      expect(listed(r.here).keys, unorderedEquals(['z', 'i', 'j']));
      expect(valuesOn(r.here), {
        'z': ['Harp'],
      });
    });

    test('and their scores go by what the library here gets', () async {
      final p = await plan(here, there());
      Snapshot without(Lane lane, String uid) {
        final left = withoutLeftOut(p, {
          (side: SyncSide.here, lane: lane, uid: uid),
        });
        final s = here.copy();
        applyToSnapshot(s, left.here);
        return s;
      }

      final kept = without(Lane.groups, 'M');
      expect(listed(kept).keys, ['z']);
      expect(valuesOn(kept), {
        'z': ['Harp'],
      });
      final got = without(Lane.details, 'a');
      expect(listed(got).keys, ['i']);
      expect(valuesOn(got), {
        'i': ['Harp'],
      });
    });
  });

  test('a one-way sync still mirrors a library', () async {
    final r = await sync(
      side(library(1, categories: [instrument])),
      side(library(9, categories: [category('y', 'Mood', [])])),
      options: twoWayNewest.copyWith(
        direction: SyncDirection.toOther,
        rule: MergeRule.alwaysThis,
      ),
    );
    expect(listed(r.there).keys, ['i']);
  });
}
