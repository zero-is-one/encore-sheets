import 'dart:convert';

import 'package:encore_sheets/features/sync/engine/records.dart';
import 'package:encore_sheets/features/sync/model/item_record.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// [over]: what it replaced, "fp@date".
  ItemRecord r(String fp, int at, [List<String> over = const []]) => ItemRecord(
    fp: fp,
    at: at,
    over: [
      for (final o in over)
        if (o.split('@') case [final fp, final at]) (fp: fp, at: int.parse(at)),
    ],
  );

  test('the version made knowing the other is taken, else the later', () {
    final knew = pick(r('new', 1, ['old@0']), r('old', 9));
    expect((knew.first, knew.clash), (true, false));
    // Later than what it replaced, for devices that only know that.
    expect(knew.record.at, 10);
    final apart = pick(r('x', 3), r('y', 5));
    expect((apart.first, apart.clash), (false, true));
    expect(apart.record.over, [(fp: 'x', at: 3)]);
    // The same whichever side works it out, also at one moment.
    for (final (a, b) in [
      (r('x', 3), r('y', 3)),
      (r('', 3), r('y', 3)),
      (r('x', 3, ['z@1']), r('x', 7, ['w@2', 'z@2'])),
      (r('x', 3, ['z@1']), r('y', 7, ['z@2'])),
    ]) {
      expect(pick(a, b).record.sameAs(pick(b, a).record), isTrue);
    }
    expect(pick(r('', 3), r('y', 3)).record.fp, 'y');
  });

  test('a version gone back to is not the one replaced before', () {
    // Set again on day 9, unknown to the one of day 5.
    final again = r('x', 9, ['y@3', 'x@1']);
    final other = r('z', 5, ['y@3', 'x@1']);
    final p = pick(again, other);
    expect((p.record.fp, p.clash), ('x', true));
    expect(p.record.over.first, (fp: 'z', at: 5));
    // The one replaced itself, from a device that was away, doesn't come back.
    expect(pick(r('x', 1, ['w@0']), other).record.fp, 'z');
    expect(pick(r('x', 1, ['w@0']), other).clash, isFalse);
    // Neither does one that only has the date of its part.
    expect(pick(r('x', 9), other).record.fp, 'z');
  });

  test('what a record without those dates replaced was made before it', () {
    ItemRecord old(List<Object> json) => recordsFromJson({
      'at': 0,
      'i': {'a': json},
    })!['a']!;
    final other = old(['z', 5, 'y', 'x']);
    expect(other.over, [(fp: 'y', at: 5), (fp: 'x', at: 5)]);
    expect(pick(r('x', 9, ['y@3']), other).record.fp, 'x');
    expect(pick(r('x', 4, ['w@1']), other).record.fp, 'z');
    expect(pick(r('x', 4, ['w@1']), other).clash, isFalse);
    // Also once it was replaced itself.
    final later = other.replacedBy('v', 12);
    expect(pick(r('x', 9, ['y@3']), later).clash, isTrue);
    // Without a history, its date may just be that of its part.
    expect(pick(r('x', 9), other).record.fp, 'z');
  });

  test('a change is dated after what it replaced, a removal is told of', () {
    final first = dated({'t/a': 'A', 't/b': 'B'}, null, (_) => 10);
    final now = dated({'t/a': 'A!'}, first, (_) => 4);
    expect(now['t/a']!.at, 11);
    expect(now['t/a']!.over, [(fp: first['t/a']!.fp, at: 10)]);
    expect((now['t/b']!.gone, now['t/b']!.at), (true, 11));
    // Nothing changed: the same records.
    expect(dated({'t/a': 'A!'}, now, (_) => 99), same(now));
    final forgot = dated({}, first, (_) => 20, forget: (_, _) => true);
    expect(forgot, isEmpty);
  });

  test('taking something out of an arrangement does not rearrange it', () {
    final first = dated(
      {
        'order': ['a', 'b', 'c'],
      },
      null,
      (_) => 1,
    );
    final less = dated(
      {
        'order': ['a', 'c', 'd'],
      },
      first,
      (_) => 5,
    );
    expect((less['order']!.fp, less['order']!.at), (first['order']!.fp, 1));
    expect(less['order']!.order, ['a', 'c', 'd']);
    final moved = dated(
      {
        'order': ['c', 'a', 'b'],
      },
      first,
      (_) => 5,
    );
    expect(moved['order']!.at, 5);
    expect(arranged(['c', 'a'], ['a', 'b', 'c'], {'a', 'b', 'c'}), [
      'c',
      'a',
      'b',
    ]);
  });

  test(
    'of one arrangement filled in differently, one wins on every device',
    () {
      const a = ItemRecord(fp: '1', at: 5, order: ['a', 'b', 'c']);
      const b = ItemRecord(fp: '1', at: 5, order: ['a', 'c', 'b']);
      expect(pick(a, b).record.order, pick(b, a).record.order);
      expect(pick(a, b).first, !pick(b, a).first);
    },
  );

  test('only what is as planned counts as landed', () {
    final before = {'x': r('1', 1), 'y': r('1', 1)};
    final planned = {
      'x': r('2', 5, ['1']),
      'y': r('2', 5, ['1']),
      'z': r('', 5),
    };
    final now = {'x': r('2', 6), 'y': r('3', 7)};
    final out = landed(planned: planned, before: before, now: now);
    expect(out['x']!.sameAs(planned['x']), isTrue);
    expect(out['y']!.sameAs(before['y']), isTrue);
    expect(out['z']!.gone, isTrue);
  });

  test('a score a sync deletes is told of, with what was known of it', () {
    final key = scoreKey('s');
    final before = {
      'x': r('2', 5, ['1']),
    };
    final rows = {key: recordsToJson(before)};
    final now = Snapshot()..goneScores['s'] = dateOf(9);
    final plan = SidePlan()
      ..ops.add(TrashScore(uid: 's', title: 'S', at: dateOf(9)));
    final out = landing(
      plan,
      now,
      rows,
      dated: dateSnapshot(now, rows: rows, only: {'s'}),
    );
    final kept = recordsFromJson(out[key])!;
    expect(kept['x']!.sameAs(before['x']), isTrue);
    expect(kept[existsItem]!.gone, isTrue);
    expect(kept[existsItem]!.at, 9);
  });

  test('records survive being saved', () {
    final all = {
      'a': r('1', 5),
      'b': r('', 5),
      'c': r('2', 9, ['1@8', '@9']),
      'd': r('2', 9, ['1@4', '@3', '3@1']),
      'order': const ItemRecord(fp: '3', at: 5, order: ['a', 'c']),
    };
    final json = jsonDecode(jsonEncode(recordsToJson(all))) as Map;
    expect(sameRecords(recordsFromJson(json)!, all), isTrue);
    // An earlier version of the app finds the fingerprints where they were.
    expect((json['i'] as Map)['d'], ['2', 9, '1', '', '3']);
  });
}
