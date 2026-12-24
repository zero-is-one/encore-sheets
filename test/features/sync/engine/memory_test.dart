import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/engine/remember.dart';
import 'package:encore_sheets/features/sync/model/ink_parts.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ink_fixtures.dart';
import 'planner_test.dart' show score, snap, t, twoWayNewest;

void main() {
  const base = inkBase;

  test('other parts go by what changed too', () async {
    SideScore rated(int n, int day) => score(
      'a',
      parts: {
        ScoreSection.details: {'rating': n},
      },
      times: {ScoreSection.details: day},
    );
    final memory = (await sync(
      snap([rated(1, 1)]),
      snap([rated(1, 1)]),
    )).memory;
    final p = await plan(
      snap([rated(1, 9)]),
      snap([rated(5, 2)]),
      memory: memory,
    );
    expect(p.there.ops, isEmpty);
    expect((p.here.ops.single as PutScore).sections, {ScoreSection.details});
    // Both changed: the newer.
    final both = await plan(
      snap([rated(2, 9)]),
      snap([rated(5, 2)]),
      memory: memory,
    );
    expect(both.here.ops, isEmpty);
    expect(both.byClock, hasLength(1));
  });

  test('what kinds of marks changed is told with what an older version of the '
      'app remembers', () async {
    SideScore side(Map<String, Object?> marks, int day) => score(
      'a',
      parts: {
        ScoreSection.details: {'title': 'Piece', 'marks': marks},
      },
      times: {ScoreSection.details: day},
    );
    Map<String, Object?> kind(String kind, String title) => {
      kind: [
        {'title': title},
      ],
    };
    Object? marks(Snapshot s) =>
        (s.scores['a']!.sections[ScoreSection.details]!.data! as Map)['marks'];

    final first = {...kind('bookmarks', 'Coda'), ...kind('notes', 'Slow')};
    final base = snap([side(first, 1)]);
    final memory = (await sync(base, base)).memory;
    expect(memory.part('a', 'marks/notes'), isNotNull);
    // It drops the pieces it doesn't know only with the part they're of.
    final older = SyncMemory(
      scores: {
        'a': {
          for (final e in memory.scores['a']!.entries)
            if (!e.key.startsWith('marks/')) e.key: e.value,
        },
      },
    );
    final noted = {...first, ...kind('notes', 'Slower')};
    final there = snap([side(noted, 5)]);
    for (final m in [memory, older]) {
      // Deleted here, by a clock that's behind.
      final here = snap([side(kind('notes', 'Slow'), 2)]);
      final one = await sync(here, base, memory: m);
      expect(marks(one.there), kind('notes', 'Slow'));
    }
    final both = await sync(
      snap([side(kind('notes', 'Slow'), 2)]),
      there,
      memory: memory,
    );
    for (final s in [both.here, both.there]) {
      expect(marks(s), kind('notes', 'Slower'));
    }
    // It synced since: the pieces left are of marks from before.
    final now = (await sync(there, there)).memory;
    final since = SyncMemory(
      scores: {
        'a': {
          ...now.scores['a']!,
          for (final e in memory.scores['a']!.entries)
            if (e.key.startsWith('marks/')) e.key: e.value,
        },
      },
    );
    final r = await sync(there, snap([side(first, 3)]), memory: since);
    expect(marks(r.here), first);
  });

  test('which notes of a setlist changed is told with what an older version '
      'of the app remembers', () async {
    Snapshot side(int day, {String name = 'Gig', String notes = 'Doors at 7'}) {
      final g = SideGroup(
        uid: 'g',
        name: name,
        at: t(day),
        data: {
          'name': name,
          'notes': notes,
          'entries': [
            {'n': 'Pause'},
          ],
        },
      );
      return Snapshot(setlists: {'g': g});
    }

    final base = side(1);
    final memory = (await sync(base, base)).memory;
    // It drops the pieces it doesn't know.
    final older = SyncMemory(groups: {...memory.groups})
      ..groups.remove('setlist/g/text')
      ..groups.remove('setlist/g/slots')
      ..groups.remove('setlist/g/slotOrder');
    expect(older.groups.length, memory.groups.length - 3);
    for (final m in [memory, older]) {
      final s = await sync(
        side(3, notes: 'Doors at 8'),
        side(5, name: 'Concert'),
        memory: m,
      );
      for (final s in [s.here, s.there]) {
        final g = s.setlists['g']!;
        expect((g.data['name'], g.data['notes']), ('Concert', 'Doors at 8'));
      }
    }
  });

  test('a deletion wins over a score unchanged since', () async {
    final memory = await synced();
    // Its clock dates the deletion before the marks.
    final gone = snap([], gone: {'a': t(2)});
    final p = await plan(snap([marked(base, at: 9)]), gone, memory: memory);
    expect(p.here.ops.single, isA<TrashScore>());
    final edited = await plan(
      snap([
        marked({
          ...base,
          '0': [pen(.9)],
        }, at: 9),
      ]),
      gone,
      memory: memory,
    );
    expect(edited.here.ops, isEmpty);
    expect(edited.there.ops.single, isA<PutScore>());
  });

  test('unless it was recovered after the deletion', () async {
    SideScore piece({DateTime? recovered}) {
      final s = score('a');
      return s.copyWith(
        sections: {
          ...s.sections,
          ScoreSection.display: SectionValue(at: recovered ?? t(1), data: null),
        },
      );
    }

    final gig = SideGroup(uid: 'g', name: 'Gig', at: t(1), data: const {});
    Snapshot dev(SideScore s, SideGroup g) =>
        Snapshot(scores: {'a': s}, setlists: {'g': g});
    final memory = (await sync(dev(piece(), gig), dev(piece(), gig))).memory;
    // Deleted there, and heard of here through another device.
    final gone = Snapshot(
      scores: {},
      goneScores: {'a': t(5)},
      goneSetlists: {'g': t(5)},
    );
    final p = await plan(
      dev(piece(recovered: t(6)), gig.recoveredAt(t(6))),
      gone,
      memory: memory,
    );
    expect(p.here.ops, isEmpty);
    expect(p.there.ops.whereType<PutScore>(), hasLength(1));
    expect(p.there.ops.whereType<PutGroup>(), hasLength(1));
    // Recovered before it.
    final before = await plan(
      dev(piece(recovered: t(4)), gig.recoveredAt(t(4))),
      gone,
      memory: memory,
    );
    expect(before.here.ops.whereType<TrashScore>(), hasLength(1));
    expect(before.here.ops.whereType<DeleteGroup>(), hasLength(1));
  });

  test('three devices through one folder', () async {
    Snapshot dev(Map<String, Object?> ink, int at) =>
        snap([marked(ink, at: at)]);
    var folder = dev(base, 1);
    var (a, b, c) = (dev(base, 1), dev(base, 1), dev(base, 1));
    final m = await synced();
    var (ma, mb, mc) = (m, m, m);

    // Each marks page 1 with a clock of its own.
    a = dev({
      ...base,
      '0': [pen(.1), pen(.3)],
    }, 9);
    b = dev({
      ...base,
      '0': [pen(.1), pen(.4)],
    }, 2);
    c = dev({
      ...base,
      '1': [pen(.2), pen(.5)],
    }, 5);
    Future<void> round() async {
      final ra = await sync(a, folder, memory: ma);
      (a, folder, ma) = (ra.here, ra.there, ra.memory);
      final rb = await sync(b, folder, memory: mb);
      (b, folder, mb) = (rb.here, rb.there, rb.memory);
      final rc = await sync(c, folder, memory: mc);
      (c, folder, mc) = (rc.here, rc.there, rc.memory);
    }

    await round();
    await round();
    for (final s in [a, b, c, folder]) {
      expect(marksOn(s, '0'), marksOf([pen(.1), pen(.3), pen(.4)]));
      expect(marksOn(s, '1'), marksOf([pen(.2), pen(.5)]));
      expect(keptOf(s), hasLength(1));
    }
    expect((await plan(a, folder, memory: ma)).changes, 0);
    expect((await plan(b, folder, memory: mb)).changes, 0);
    expect((await plan(c, folder, memory: mc)).changes, 0);
  });

  group('what is remembered', () {
    test('not a part that still differs', () async {
      final before = await synced();
      final here = snap([
        marked({
          ...base,
          '0': [pen(.5)],
        }),
      ]);
      final there = snap([marked(base)]);
      // Nothing landed, or it was left out.
      final m = remembered(
        before: before,
        here: fingerprintsOf(here),
        there: fingerprintsOf(there),
        options: twoWayNewest,
        plan: SyncPlan(),
      );
      expect(m.sameAs(before), isTrue);
      final first = remembered(
        before: null,
        here: fingerprintsOf(here),
        there: fingerprintsOf(there),
        options: twoWayNewest,
        plan: SyncPlan(),
      );
      expect(first.inkWas('a', '0'), isNull);
      expect(first.inkWas('a', '1'), isNotNull);
      expect(first.inkWas('a', '5'), '');
    });

    test('not a part the options leave out', () async {
      final s = snap([marked(base)]);
      final m = remembered(
        before: null,
        here: fingerprintsOf(s),
        there: fingerprintsOf(s),
        options: twoWayNewest.copyWith(annotations: false, groups: false),
        plan: SyncPlan(),
      );
      expect(m.knowsInk('a'), isFalse);
      expect(m.part('a', 'details'), isNotNull);
    });

    test('one-way: only what was written', () async {
      final s = snap([marked(base)]);
      const toOther = PlannerOptions(
        direction: SyncDirection.toOther,
        rule: MergeRule.alwaysThis,
      );
      expect((await sync(s, s, options: toOther)).memory.scores, isEmpty);
      final r = await sync(
        snap([
          marked({
            ...base,
            '0': [pen(.5)],
          }),
        ]),
        s,
        options: toOther,
      );
      expect(r.memory.knowsInk('a'), isTrue);
      expect(r.memory.part('a', 'details'), isNull);
    });

    test('scores that are gone are dropped', () async {
      final m = remembered(
        before: await synced(),
        here: fingerprintsOf(snap([])),
        there: fingerprintsOf(snap([marked(base)])),
        options: twoWayNewest,
        plan: SyncPlan(),
      );
      expect(m.scores, isEmpty);
    });

    test('it survives being saved', () async {
      final m = await synced();
      expect(SyncMemory.fromJson(m.toJson()).sameAs(m), isTrue);
    });
  });
}
