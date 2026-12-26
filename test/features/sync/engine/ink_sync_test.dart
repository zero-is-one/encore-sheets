import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/model/ink_parts.dart';
import 'package:encore_sheets/features/sync/model/item_record.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sides.dart';

void main() {
  final base = {
    '0': [pen(.1)],
    '1': [pen(.2)],
  };

  void expectSettled(Synced r) {
    expect(pagesOf(r.here), pagesOf(r.there));
    expect(plan(r.here, r.there).changes, 0);
  }

  /// Score "a" marked with [ink] on day [at], after a sync when both sides
  /// had [base].
  Snapshot since(Map<String, Object?>? ink, int at) =>
      edited(both(marked(base)).here, marked(ink, at: at));

  test('the side that changed wins, whatever its clock says', () {
    final now = {
      '0': [pen(.1), pen(.5)],
      '1': [pen(.2)],
    };
    final old = both(marked(base, at: 9)).here;
    // Edited there, by a tablet whose clock is far behind.
    final r = sync(old, edited(old, marked(now, at: 2)));
    expect(r.plan.there.ops, isEmpty);
    expect(inkOf(r.here), now);
    expect(r.plan.keptInk, isEmpty);
    expect(r.plan.byClock, isEmpty);
    expect(
      r.here.scores['a']!.sections[ScoreSection.annotations]!.at.isAfter(t(9)),
      isTrue,
    );
  });

  test('different pages marked on two devices are both kept', () {
    final r = sync(
      since({
        ...base,
        '0': [pen(.1), pen(.5)],
      }, 5),
      since({
        ...base,
        '1': [pen(.2), pen(.6)],
      }, 6),
    );
    expect(inkOf(r.here), {
      '0': [pen(.1), pen(.5)],
      '1': [pen(.2), pen(.6)],
    });
    expectSettled(r);
    expect(r.plan.keptInk, isEmpty);
    expect(r.plan.byClock, isEmpty);
  });

  test('a stroke erased, synced and undone, and that page marked there: both '
      'are kept', () {
    final had = {
      '0': [pen(.1), pen(.5)],
    };
    final less = {
      '0': [pen(.1)],
    };
    final first = both(marked(had));
    final erased = sync(edited(first.here, marked(less, at: 3)), first.there);
    final r = sync(
      edited(erased.here, marked(had, at: 4)),
      edited(
        erased.there,
        marked({
          '0': [pen(.1), pen(.7)],
        }, at: 5),
      ),
    );
    expect(marksOn(r.here, '0'), hasLength(3));
    expect(keptOf(r.here), hasLength(1));
    expectSettled(r);
  });

  test('so they are with records from before versions were dated', () {
    /// [s] as an earlier version of the app kept it.
    Snapshot undated(Snapshot s) {
      final out = s.copy();
      for (final x in s.scores.values) {
        final json = recordsToJson(x.records!)..remove('d');
        out.scores[x.uid] = x.copyWith(records: recordsFromJson(json));
      }
      return out;
    }

    final had = {
      '0': [pen(.1), pen(.5)],
    };
    final first = both(marked(had));
    final erased = sync(
      edited(
        first.here,
        marked({
          '0': [pen(.1)],
        }, at: 3),
      ),
      first.there,
    );
    final drawn = {
      '0': [pen(.1), pen(.7)],
    };
    for (final (undone, drew) in [(5, 4), (4, 5)]) {
      final r = sync(
        edited(undated(erased.here), marked(had, at: undone)),
        edited(undated(erased.there), marked(drawn, at: drew)),
      );
      expect(marksOn(r.here, '0'), hasLength(3), reason: 'undone on $undone');
      expect(keptOf(r.here), hasLength(1));
      expectSettled(r);
    }
  });

  group('the same page marked on both', () {
    Snapshot mine() => since({
      ...base,
      '0': [pen(.1), pen(.5)],
    }, 6);
    Snapshot theirs() => since({
      ...base,
      '0': [pen(.1), pen(.7)],
    }, 5);
    late Synced r;
    setUp(() => r = sync(mine(), theirs()));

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

    test('half landed and run again, there is still one layer', () {
      // Only the other side got the changes.
      final again = sync(mine(), r.there);
      expectSettled(again);
      expect(keptOf(again.here), hasLength(1));
      expect(pagesOf(again.here)['0'], hasLength(4));
      expect(again.plan.keptInk, isEmpty);
    });

    test('worked out on either side, the content is the same', () {
      expect(pagesOf(sync(theirs(), mine()).here), pagesOf(r.here));
    });

    test('marked again on both: the first layer stays as it is', () {
      Snapshot more(Snapshot s, double x, int at) {
        final ink = (inkOf(s)! as Map).cast<String, Object?>();
        return edited(
          s,
          marked({
            ...ink,
            '0': [...ink['0']! as List<Object?>, pen(x)],
          }, at: at),
        );
      }

      final next = sync(more(r.here, .8, 8), more(r.there, .9, 9));
      expectSettled(next);
      expect(keptOf(next.here), hasLength(2));
      expect(
        marksOn(next.here, '0'),
        marksOf([
          for (final x in [.1, .5, .7, .8, .9]) pen(x),
        ]),
      );
    });
  });

  test('no layer when the newer version has every mark', () {
    final r = sync(
      since({
        ...base,
        '0': [pen(.1), pen(.5), pen(.7)],
      }, 6),
      since({
        ...base,
        '0': [pen(.1), pen(.7)],
      }, 5),
    );
    expectSettled(r);
    expect(keptOf(r.here), isEmpty);
    expect(r.plan.keptInk, isEmpty);
  });

  test('a page cleared on one side and marked on the other', () {
    final now = {
      ...base,
      '0': [pen(.1), pen(.5)],
    };
    final cleared = {
      '1': [pen(.2)],
    };
    // Cleared last: the page shows empty, the marks are on the layer.
    final a = sync(since(cleared, 9), since(now, 5));
    expectSettled(a);
    final id = keptOf(a.here).single['id'];
    expect([for (final i in pagesOf(a.here)['0']!) (i! as Map)['l']], [id, id]);
    // Marked last: the marks show, and an empty page adds nothing.
    final b = sync(since(cleared, 5), since(now, 9));
    expect(inkOf(b.here), now);
    expect(b.plan.keptInk, isEmpty);
    // Cleared whole, and nothing left of the ink at all.
    final c = sync(since(null, 9), since(now, 5));
    expectSettled(c);
    expect(marksOn(c.here, '0'), marksOf([pen(.1), pen(.5)]));
    expect(pagesOf(c.here).containsKey('1'), isFalse);
  });

  test('first sync: pages that differ count as marked on both', () {
    final r = sync(
      marked({
        '0': [pen(.5)],
      }, at: 5),
      marked({
        '0': [pen(.7)],
        '1': [pen(.2)],
      }, at: 6),
    );
    expectSettled(r);
    expect(marksOn(r.here, '0'), marksOf([pen(.5), pen(.7)]));
    expect(marksOn(r.here, '1'), marksOf([pen(.2)]));
    expect(keptOf(r.here).single['name'], 'From Studio, Dec 16');
  });

  test('text, stamps and layers come through a merge', () {
    const text = {'k': 'text', 'l': 7, 't': 'dolce', 's': 12};
    const stamp = {
      'k': 'stamp',
      'l': 0,
      't': 'cs-st1',
      'p': [.3, .3],
    };
    final here = marked({
      '0': [text],
      'layers': [
        {'id': 7, 'name': 'Anna'},
      ],
    }, at: 6)..layers.addAll({'0': 'Performance'});
    final there =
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
          }, at: 5)
          ..stamps['cs-st1'] = {'name': 'Bow'}
          ..layers.addAll({'0': 'Performance', '30': 'Cues'});
    final r = sync(here, there);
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

  test('three devices through one folder', () {
    final start = both(marked(base)).here;
    Snapshot folder = start;
    // Each marks a page with a clock of its own.
    final devices = [
      edited(
        start,
        marked({
          ...base,
          '0': [pen(.1), pen(.3)],
        }, at: 9),
      ),
      edited(
        start,
        marked({
          ...base,
          '0': [pen(.1), pen(.4)],
        }, at: 2),
      ),
      edited(
        start,
        marked({
          ...base,
          '1': [pen(.2), pen(.5)],
        }, at: 5),
      ),
    ];
    for (var round = 0; round < 2; round++) {
      for (var i = 0; i < devices.length; i++) {
        final r = sync(devices[i], folder, folder: true);
        devices[i] = r.here;
        folder = r.there;
      }
    }
    for (final s in [...devices, folder]) {
      expect(marksOn(s, '0'), marksOf([pen(.1), pen(.3), pen(.4)]));
      expect(marksOn(s, '1'), marksOf([pen(.2), pen(.5)]));
      expect(keptOf(s), hasLength(1));
      expect(plan(s, folder, folder: true).changes, 0);
    }
  });

  group('mirroring still mirrors', () {
    const toOther = SyncOptions(direction: SyncDirection.toOther);
    final more = {
      ...base,
      '1': [pen(.6)],
    };

    test('and says which scores lose newer marks', () {
      final old = both(marked(base, at: 9)).here;
      final p = plan(old, edited(old, marked(more)), options: toOther);
      final put = p.there.ops.single as PutScore;
      expect(put.score.sections[ScoreSection.annotations]!.data, base);
      expect(p.replacedInk[SyncSide.there], {'a'});
      // Only the source changed: nothing to warn about.
      final fine = plan(edited(old, marked(more)), old, options: toOther);
      expect(fine.there.changes, 1);
      expect(fine.replacedInk[SyncSide.there], isEmpty);
    });

    test('never synced before: newer marks count', () {
      Set<String> replaced(int target) => plan(
        marked(base, at: 5),
        marked(more, at: target),
        options: toOther,
      ).replacedInk[SyncSide.there]!;
      expect(replaced(9), {'a'});
      expect(replaced(2), isEmpty);
    });
  });
}
