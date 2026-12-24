import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/plan_filter.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ink_fixtures.dart';
import 'planner_test.dart' show score, snap, t, twoWayNewest;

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

  test('a new score that does not say its libraries is put in one, and '
      'stays there until it does', () async {
    const groups = ScoreSection.groups;
    List<Object?>? of(Snapshot s) =>
        (s.scores['a']!.sections[groups]?.data as Map?)?['libraries'] as List?;
    final a = score('a');
    final from = Snapshot(
      scores: {
        'a': a.copyWith(sections: {...a.sections}..remove(groups)),
      },
    );
    for (final options in [
      twoWayNewest,
      twoWayNewest.copyWith(groups: false),
    ]) {
      var r = await sync(
        Snapshot(libraries: {'M': library(1)}),
        from,
        options: options,
      );
      expect(of(r.here), ['M']);
      for (var i = 0; i < 2; i++) {
        r = await sync(r.here, r.there, memory: r.memory);
        expect(
          [of(r.here), of(r.there)],
          [
            ['M'],
            null,
          ],
        );
      }
      final said = r.there.scores['a']!;
      r.there
        ..libraries['N'] = SideGroup(
          uid: 'N',
          name: 'Band',
          at: t(3),
          data: const {'name': 'Band'},
        )
        ..scores['a'] = said.copyWith(
          sections: {
            ...said.sections,
            groups: SectionValue(
              at: t(3),
              data: const {
                'libraries': ['N'],
              },
            ),
          },
        );
      r = await sync(r.here, r.there, memory: r.memory);
      expect(
        [of(r.here), of(r.there)],
        [
          ['N'],
          ['N'],
        ],
      );
    }
  });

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

  group('setlist folders arranged on two devices since the last sync', () {
    Snapshot arranged(
      int day,
      List<String> kept, [
      Map<String, Object?> places = const {},
    ]) {
      final l = library(1);
      return Snapshot(
        libraries: {
          'M': SideGroup(
            uid: l.uid,
            name: l.name,
            at: l.at,
            data: {
              ...l.data,
              libraryFoldersKey: {
                'kept': kept,
                'places': places,
                'at': t(day).toIso8601String(),
              },
            },
          ),
        },
      );
    }

    Map<Object?, Object?> folders(Snapshot s) =>
        data(s)[libraryFoldersKey]! as Map;

    test('are all kept', () async {
      final base = arranged(1, ['Gigs', 'Old'], {'s:a': 1.0, 's:b': 2.0});
      final memory = (await sync(base, base)).memory;
      final r = await sync(
        arranged(9, ['Church', 'Gigs', 'Old'], {'s:a': 3.0, 's:b': 2.0}),
        arranged(5, ['Gigs', 'Jazz'], {'s:a': 1.0, 's:b': 2.0, 's:c': 4.0}),
        memory: memory,
      );
      for (final s in [r.here, r.there]) {
        expect(folders(s)['kept'], ['Church', 'Gigs', 'Jazz']);
        expect(folders(s)['places'], {'s:a': 3.0, 's:b': 2.0, 's:c': 4.0});
      }
      expect((await plan(r.here, r.there, memory: r.memory)).changes, 0);
      // Those are remembered too.
      final next = await sync(
        arranged(20, ['Church', 'Jazz']),
        r.there,
        memory: r.memory,
      );
      expect(folders(next.there)['kept'], ['Church', 'Jazz']);
      expect(folders(next.there)['places'], isEmpty);
    });

    test('go by the only one that did, with a clock that is behind', () async {
      final base = arranged(9, ['Gigs']);
      final memory = (await sync(base, base)).memory;
      final r = await sync(arranged(2, ['Church']), base, memory: memory);
      expect(folders(r.there)['kept'], ['Church']);
      expect(r.plan.byClock, isEmpty);
      // Not known to an older version of the app: the dates decide.
      final older = SyncMemory(
        scores: memory.scores,
        groups: {...memory.groups}
          ..removeWhere((name, _) => name.startsWith('folders/')),
      );
      final old = await sync(arranged(2, ['Church']), base, memory: older);
      expect(folders(old.here)['kept'], ['Gigs']);
    });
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

  test('a score in no library is the same as one sent without them', () async {
    Snapshot piece(Object? libraries) => snap([
      score('a', parts: {ScoreSection.groups: libraries}),
    ]);
    const toThis = SyncOptions(
      direction: SyncDirection.toThis,
      rule: MergeRule.alwaysOther,
    );
    final none = piece({'libraries': <String>[]});
    final there = piece(null);
    expect(there.scores['a']!.sections[ScoreSection.groups]?.data, isNull);
    expect((await plan(none, there, options: toThis)).changes, 0);
    expect((await plan(there, none, options: toThis)).changes, 0);
    // Taken out of one there.
    final one = piece({
      'libraries': ['M'],
    });
    expect((await plan(one, none, options: toThis)).changes, 1);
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
