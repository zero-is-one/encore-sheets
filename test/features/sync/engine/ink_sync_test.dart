import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/ink_merge.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/model/ink_parts.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ink_fixtures.dart';
import 'planner_test.dart' show snap, t;

void main() {
  const base = inkBase;

  void expectSettled(
    ({Snapshot here, Snapshot there, SyncMemory memory, SyncPlan plan}) r,
  ) => expect(
    sameInk(
      r.here.scores['a']!.sections[ScoreSection.annotations],
      r.there.scores['a']!.sections[ScoreSection.annotations],
    ),
    isTrue,
  );

  test('the side that changed wins, whatever its clock says', () async {
    final memory = await synced();
    final edited = {
      '0': [pen(.1), pen(.5)],
      '1': [pen(.2)],
    };
    // Edited there, by a tablet whose clock is far behind.
    final r = await sync(
      snap([marked(base, at: 9)]),
      snap([marked(edited)]),
      memory: memory,
    );
    expect(r.plan.there.ops, isEmpty);
    expect(inkOf(r.here), edited);
    expect(r.plan.keptInk, isEmpty);
    expect(r.plan.byClock, isEmpty);
    // Written over a later date, so apps that go by dates agree.
    expect(
      r.here.scores['a']!.sections[ScoreSection.annotations]!.at.isAfter(t(9)),
      isTrue,
    );
  });

  test('different pages marked on two devices are both kept', () async {
    final r = await sync(
      snap([
        marked({
          ...base,
          '0': [pen(.1), pen(.5)],
        }, at: 5),
      ]),
      snap([
        marked({
          ...base,
          '1': [pen(.2), pen(.6)],
        }, at: 6),
      ]),
      memory: await synced(),
    );
    expect(inkOf(r.here), {
      '0': [pen(.1), pen(.5)],
      '1': [pen(.2), pen(.6)],
    });
    expectSettled(r);
    expect(r.plan.keptInk, isEmpty);
    expect(r.plan.byClock, isEmpty);
  });

  group('the same page marked on both', () {
    late ({Snapshot here, Snapshot there, SyncMemory memory, SyncPlan plan}) r;
    setUp(() async {
      r = await sync(
        snap([
          marked({
            ...base,
            '0': [pen(.1), pen(.5)],
          }, at: 6),
        ]),
        snap([
          marked({
            ...base,
            '0': [pen(.1), pen(.7)],
          }, at: 5),
        ]),
        memory: await synced(),
      );
    });

    test('the newer shows, the other goes on a hidden layer', () {
      expectSettled(r);
      final layer = keptOf(r.here).single;
      expect(layer['name'], "From Anna's iPad, Dec 16");
      final page = pagesOf(r.here)['0']!.cast<Map<String, Object?>>();
      expect(page.take(2), [pen(.1), pen(.5)]);
      expect(page.skip(2), [
        pen(.1, layer: layer['id']! as int),
        pen(.7, layer: layer['id']! as int),
      ]);
      expect(pagesOf(r.here)['1'], [pen(.2)]);
      expect(r.plan.keptInk, {'a'});
    });

    test('a second sync finds nothing, with or without memory', () async {
      expect((await plan(r.here, r.there, memory: r.memory)).changes, 0);
      expect((await plan(r.here, r.there)).changes, 0);
    });

    test('half landed and run again, there is still one layer', () async {
      // Only the other side got the changes.
      final here = snap([
        marked({
          ...base,
          '0': [pen(.1), pen(.5)],
        }, at: 6),
      ]);
      for (final memory in [null, await synced()]) {
        final again = await sync(here, r.there, memory: memory);
        expectSettled(again);
        expect(keptOf(again.here), hasLength(1));
        expect(pagesOf(again.here)['0'], hasLength(4));
        expect(again.plan.keptInk, isEmpty);
      }
    });

    test('worked out on either side, the content is the same', () async {
      final turned = await sync(
        snap([
          marked({
            ...base,
            '0': [pen(.1), pen(.7)],
          }, at: 5),
        ]),
        snap([
          marked({
            ...base,
            '0': [pen(.1), pen(.5)],
          }, at: 6),
        ]),
        memory: await synced(),
      );
      expect(pagesOf(turned.here), pagesOf(r.here));
    });

    test('marked again on both: the first layer stays as it is', () async {
      Snapshot more(Snapshot s, double x, int at) {
        final ink = (inkOf(s)! as Map).cast<String, Object?>();
        return snap([
          marked({
            ...ink,
            '0': [...ink['0']! as List<Object?>, pen(x)],
          }, at: at),
        ]);
      }

      final next = await sync(
        more(r.here, .8, 8),
        more(r.there, .9, 9),
        memory: r.memory,
      );
      expectSettled(next);
      expect(keptOf(next.here), hasLength(2));
      expect(
        marksOn(next.here, '0'),
        marksOf([
          for (final x in [.1, .5, .7, .8, .9]) pen(x),
        ]),
      );
      expect((await plan(next.here, next.there)).changes, 0);
    });
  });

  test('no layer when the newer version has every mark', () async {
    final r = await sync(
      snap([
        marked({
          ...base,
          '0': [pen(.1), pen(.5), pen(.7)],
        }, at: 6),
      ]),
      snap([
        marked({
          ...base,
          '0': [pen(.1), pen(.7)],
        }, at: 5),
      ]),
      memory: await synced(),
    );
    expectSettled(r);
    expect(keptOf(r.here), isEmpty);
    expect(r.plan.keptInk, isEmpty);
  });

  test('a page cleared on one side and marked on the other', () async {
    final memory = await synced();
    final edited = {
      ...base,
      '0': [pen(.1), pen(.5)],
    };
    final cleared = {
      '1': [pen(.2)],
    };
    // Cleared last: the page shows empty, the marks are on the layer.
    final a = await sync(
      snap([marked(cleared, at: 9)]),
      snap([marked(edited, at: 5)]),
      memory: memory,
    );
    expectSettled(a);
    final id = keptOf(a.here).single['id'];
    expect([for (final i in pagesOf(a.here)['0']!) (i! as Map)['l']], [id, id]);
    // Marked last: the marks show, and an empty page adds nothing.
    final b = await sync(
      snap([marked(cleared, at: 5)]),
      snap([marked(edited, at: 9)]),
      memory: memory,
    );
    expect(inkOf(b.here), edited);
    expect(b.plan.keptInk, isEmpty);
    // Cleared whole, and nothing left of the ink at all.
    final c = await sync(
      snap([marked(null, at: 9)]),
      snap([marked(edited, at: 5)]),
      memory: memory,
    );
    expectSettled(c);
    expect(marksOn(c.here, '0'), marksOf([pen(.1), pen(.5)]));
    expect(pagesOf(c.here).containsKey('1'), isFalse);
  });

  test('first sync: pages that differ count as marked on both', () async {
    final r = await sync(
      snap([
        marked({
          '0': [pen(.5)],
        }, at: 5),
      ]),
      snap([
        marked({
          '0': [pen(.7)],
          '1': [pen(.2)],
        }, at: 6),
      ]),
    );
    expectSettled(r);
    expect(marksOn(r.here, '0'), marksOf([pen(.5), pen(.7)]));
    expect(marksOn(r.here, '1'), marksOf([pen(.2)]));
    expect(keptOf(r.here).single['name'], 'From Studio, Dec 16');
  });

  test('text, stamps and layers come through a merge', () async {
    const text = {'k': 'text', 'l': 7, 't': 'dolce', 's': 12};
    const stamp = {
      'k': 'stamp',
      'l': 0,
      't': 'cs-st1',
      'p': [.3, .3],
    };
    final here = snap([
      marked({
        '0': [text],
        'layers': [
          {'id': 7, 'name': 'Anna'},
        ],
      }, at: 6),
    ])..layers.addAll({'0': 'Performance'});
    final there =
        snap([
            marked({
              '0': [
                stamp,
                {
                  'k': 'pen',
                  'l': 9,
                  'p': [.4],
                },
              ],
              '1': [pen(.5, layer: 30)],
              'layers': [
                {'id': 9, 'name': 'Ben'},
              ],
            }, at: 5),
          ])
          ..stamps['cs-st1'] = {'name': 'Bow'}
          ..layers.addAll({'0': 'Performance', '30': 'Cues'});
    final r = await sync(
      here,
      there,
      // Neither had any marks when they last synced.
      memory: SyncMemory(
        scores: {
          'a': {SyncMemory.ink: ''},
        },
      ),
    );
    expectSettled(r);
    expect(
      marksOn(r.here, '0'),
      marksOf([
        text,
        stamp,
        {
          'k': 'pen',
          'p': [.4],
        },
      ]),
    );
    expect(
      [for (final l in inkLayersOf(inkOf(r.here))) l['name']],
      ['Anna', 'Ben', "From Anna's iPad, Dec 16"],
    );
    expect(r.here.stamps.keys, ['cs-st1']);
    expect(r.here.layers['30'], 'Cues');
  });

  group('when the PDF changed too', () {
    test('the losing side\'s marks go on the layer', () async {
      final memory = await synced();
      // A page was put in front here (the marks moved along); there page 2
      // was marked since.
      final r = await sync(
        snap([
          marked(
            {
              '1': [pen(.1)],
              '2': [pen(.2)],
            },
            at: 5,
            pdf: 'longer',
            pdfAt: 5,
            pages: 3,
          ),
        ]),
        snap([
          marked({
            ...base,
            '1': [pen(.2), pen(.6)],
          }, at: 9),
        ]),
        memory: memory,
      );
      expectSettled(r);
      final id = keptOf(r.here).single['id']! as int;
      expect(pagesOf(r.here), {
        '1': [pen(.1), pen(.2, layer: id), pen(.6, layer: id)],
        '2': [pen(.2)],
      });
      expect(r.plan.keptInk, {'a'});
      expect((await plan(r.here, r.there, memory: r.memory)).changes, 0);
    });

    test('marks past the last page go on the last page', () async {
      final r = await sync(
        snap([marked({}, at: 5, pdf: 'short', pdfAt: 9, pages: 1)]),
        snap([
          marked({
            '1': [pen(.6)],
          }, at: 9),
        ]),
      );
      expectSettled(r);
      expect(pagesOf(r.there).keys, ['0']);
      expect(marksOn(r.there, '0'), marksOf([pen(.6)]));
    });
  });

  group('mirroring still mirrors', () {
    const toOther = PlannerOptions(
      direction: SyncDirection.toOther,
      rule: MergeRule.alwaysThis,
    );

    test('and says which scores lose newer marks', () async {
      final memory = await synced();
      final p = await plan(
        snap([marked(base, at: 9)]),
        snap([
          marked({
            ...base,
            '1': [pen(.6)],
          }),
        ]),
        memory: memory,
        options: toOther,
      );
      final put = p.there.ops.single as PutScore;
      expect(put.score.sections[ScoreSection.annotations]!.data, base);
      expect(p.replacedInk[SyncSide.there], {'a'});
      // Only the source changed: nothing to warn about.
      final fine = await plan(
        snap([
          marked({
            ...base,
            '1': [pen(.6)],
          }),
        ]),
        snap([marked(base, at: 9)]),
        memory: memory,
        options: toOther,
      );
      expect(fine.replacedInk[SyncSide.there], isEmpty);
    });

    test('nothing remembered: newer marks count', () async {
      final older = {
        ...base,
        '1': [pen(.6)],
      };
      Future<Set<String>> replaced(int target) async => (await plan(
        snap([marked(base, at: 5)]),
        snap([marked(older, at: target)]),
        options: toOther,
      )).replacedInk[SyncSide.there]!;
      expect(await replaced(9), {'a'});
      expect(await replaced(2), isEmpty);
    });
  });

  test('asking rules still ask about the whole ink', () async {
    final p = await plan(
      snap([marked(base)]),
      snap([
        marked({
          ...base,
          '1': [pen(.6)],
        }),
      ]),
      options: const PlannerOptions(
        direction: SyncDirection.twoWay,
        rule: MergeRule.ask,
      ),
    );
    expect(p.unanswered, 1);
    expect(p.changes, 0);
  });
}
