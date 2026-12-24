import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sides.dart';

/// Libraries with their categories and folders, and the values scores have.
void main() {
  /// Both sides after a sync of what two devices made of [base].
  Synced meet(Snapshot base, Snapshot here, Snapshot there) {
    final r = both(base);
    final out = sync(edited(r.here, here), edited(r.there, there));
    expect(plan(out.here, out.there).changes, 0);
    return out;
  }

  Map<String, Object?> category(
    String uid,
    String name,
    List<String> values, {
    bool single = false,
  }) => {
    'uid': uid,
    'name': name,
    'values': values,
    if (single) 'single': true,
  };

  /// Library "M" with [categories], and score "a" in it with [values].
  Snapshot sorted(
    List<Map<String, Object?>> categories,
    int at, {
    String name = '',
    Map<String, List<String>> values = const {},
    int valued = 1,
    Object? folders,
  }) => Snapshot(
    libraries: {
      'M': SideGroup(
        uid: 'M',
        name: name,
        at: t(at),
        data: {
          'name': name,
          if (categories.isNotEmpty) 'categories': categories,
          libraryFoldersKey: ?folders,
        },
      ),
    },
    scores: {
      'a': score(
        'a',
        parts: {
          ScoreSection.details: {
            'title': 'Piece',
            if (values.isNotEmpty) 'categories': values,
          },
          ScoreSection.groups: {
            'libraries': ['M'],
          },
        },
        times: {ScoreSection.details: valued},
      ),
    },
  );
  Map<String, List<String>> listed(Snapshot s) => {
    for (final c in (s.libraries['M']!.data['categories'] as List?) ?? const [])
      (c as Map)['uid'] as String: (c['values'] as List).cast(),
  };
  Object? valuesOf(Snapshot s) => detailsOf(s)['categories'];
  final instrument = category('i', 'Instrument', ['Piano', 'Violin']);

  test('one named here keeps the categories made there', () {
    for (final (named, made) in [(2, 5), (5, 2)]) {
      final r = sync(
        sorted([instrument], made),
        sorted(const [], named, name: 'Band'),
      );
      for (final s in [r.here, r.there]) {
        expect(s.libraries['M']!.data['name'], 'Band');
        expect(listed(s).keys, ['i']);
      }
      expect(plan(r.here, r.there).changes, 0);
    }
  });

  test('categories and values added on both are all kept, deleted ones '
      'stay deleted', () {
    final r = meet(
      sorted([
        instrument,
        category('m', 'Mood', ['Calm']),
      ], 1),
      sorted([
        category('i', 'Instrument', ['Piano', 'Tuba']),
        category('x', 'Age', ['Kids']),
      ], 2),
      sorted([
        category('i', 'Instrument', ['Piano', 'Violin', 'Harp']),
        category('m', 'Mood', ['Calm']),
        category('y', 'Era', ['Baroque']),
      ], 9),
    );
    for (final s in [r.here, r.there]) {
      expect(listed(s).keys, unorderedEquals(['i', 'x', 'y']));
      expect(listed(s)['i'], unorderedEquals(['Piano', 'Tuba', 'Harp']));
    }
  });

  test('a value deleted there is gone from a score that got it here '
      'meanwhile', () {
    final r = meet(
      sorted([instrument], 1),
      sorted(
        [instrument],
        1,
        values: {
          'i': ['Violin'],
        },
        valued: 5,
      ),
      sorted([
        category('i', 'Instrument', ['Piano']),
      ], 9),
    );
    for (final s in [r.here, r.there]) {
      expect(listed(s)['i'], ['Piano']);
      expect(valuesOf(s), isNull);
    }
  });

  test('a category deleted here comes back when something was put in it '
      'there, with its scores', () {
    final base = sorted(
      [instrument],
      1,
      values: {
        'i': ['Piano'],
      },
    );
    final r = meet(
      base,
      sorted(const [], 2),
      sorted(
        [
          category('i', 'Instrument', ['Piano', 'Violin', 'Harp']),
        ],
        9,
        values: {
          'i': ['Piano'],
        },
      ),
    );
    for (final s in [r.here, r.there]) {
      expect(listed(s)['i'], contains('Harp'));
      // Every value a score has is one its category lists.
      for (final v in ((valuesOf(s) as Map?)?['i'] as List?) ?? const []) {
        expect(listed(s)['i'], contains(v));
      }
    }
    expect(valuesOf(r.there), {
      'i': ['Piano'],
    });
  });

  test('a value deleted stays deleted when its category goes too', () {
    final harp = category('i', 'Instrument', ['Piano', 'Harp']);
    final start = both(sorted([harp], 1));
    // One deletes Harp, another the category; a third hears of both.
    final r = sync(
      edited(
        start.here,
        sorted([
          category('i', 'Instrument', ['Piano']),
        ], 3),
      ),
      edited(start.there, sorted(const [], 5)),
    );
    expect(listed(r.here), isEmpty);
    final third = edited(
      start.here,
      sorted([
        category('i', 'Instrument', ['Piano', 'Harp', 'Tuba']),
      ], 9),
    );
    final last = sync(third, r.here);
    for (final s in [last.here, last.there]) {
      expect(listed(s)['i'], isNot(contains('Harp')));
      expect(listed(s)['i'], contains('Tuba'));
    }
  });

  test('of a category for one value, two devices\' scores keep the later', () {
    final level = category('l', 'Level', ['1', '2'], single: true);
    final r = meet(
      sorted([level], 1),
      sorted(
        [level],
        1,
        values: {
          'l': ['1'],
        },
        valued: 5,
      ),
      sorted(
        [level],
        1,
        values: {
          'l': ['2'],
        },
        valued: 7,
      ),
    );
    for (final s in [r.here, r.there]) {
      expect(valuesOf(s), {
        'l': ['2'],
      });
    }
  });

  test('left out, its scores get only values it lists', () {
    final r = sync(
      sorted(
        [instrument],
        5,
        values: {
          'i': ['Piano'],
        },
        valued: 5,
      ),
      sorted(const [], 1),
      leftOut: {(side: SyncSide.there, lane: Lane.groups, uid: 'M')},
    );
    expect(listed(r.there), isEmpty);
    expect(valuesOf(r.there), isNull);
    // They come with it.
    final next = sync(r.here, r.there);
    expect(valuesOf(next.there), {
      'i': ['Piano'],
    });
  });

  test('categories both made under one name are one, on scores too', () {
    final here = sorted(
      [
        category('z', 'instrument', ['Harp']),
      ],
      5,
      values: {
        'z': ['Harp'],
      },
      valued: 5,
    );
    final r = sync(here, sorted([instrument], 2));
    for (final s in [r.here, r.there]) {
      expect(listed(s).keys, ['i']);
      expect(listed(s)['i'], unorderedEquals(['Harp', 'Piano', 'Violin']));
      expect(valuesOf(s), {
        'i': ['Harp'],
      });
    }
    expect(plan(r.here, r.there).changes, 0);
    // Not when several could be the one.
    final two = sync(
      here,
      sorted([
        instrument,
        category('j', 'Instrument', ['Oboe']),
      ], 2),
    );
    expect(listed(two.here).keys, unorderedEquals(['z', 'i', 'j']));
  });

  test('setlist folders arranged on two devices are all kept', () {
    Object arranged(List<String> kept, Map<String, Object?> places, int at) => {
      'kept': kept,
      'places': places,
      'at': t(at).toIso8601String(),
    };
    final r = meet(
      sorted(
        const [],
        1,
        folders: arranged(['Gigs', 'Old'], {'s:a': 1.0, 's:b': 2.0}, 1),
      ),
      sorted(
        const [],
        1,
        folders: arranged(
          ['Church', 'Gigs', 'Old'],
          {'s:a': 3.0, 's:b': 2.0},
          9,
        ),
      ),
      sorted(
        const [],
        1,
        folders: arranged(
          ['Gigs', 'Jazz'],
          {'s:a': 1.0, 's:b': 2.0, 's:c': 4.0},
          5,
        ),
      ),
    );
    for (final s in [r.here, r.there]) {
      final f = s.libraries['M']!.data[libraryFoldersKey]! as Map;
      expect(f['kept'], ['Church', 'Gigs', 'Jazz']);
      expect(f['places'], {'s:a': 3.0, 's:b': 2.0, 's:c': 4.0});
    }
  });

  test('one deleted there takes its scores out of it', () {
    final base = both(sorted([instrument], 1)).here;
    final r = sync(
      base,
      edited(
        base,
        Snapshot(
          goneLibraries: {'M': t(5)},
          scores: {
            'a': score(
              'a',
              parts: {
                ScoreSection.details: {'title': 'Piece'},
                ScoreSection.groups: {'libraries': <String>[]},
              },
            ),
          },
        ),
      ),
    );
    expect(r.here.libraries, isEmpty);
    expect(r.here.scores['a']!.sections[ScoreSection.groups]!.data, {
      'libraries': <String>[],
    });
    expect(plan(r.here, r.there).changes, 0);
  });

  test('one way, the other is made to match', () {
    final r = sync(
      sorted([instrument], 1),
      sorted([category('y', 'Mood', [])], 9),
      options: const SyncOptions(direction: SyncDirection.toOther),
    );
    expect(listed(r.there).keys, ['i']);
  });
}
