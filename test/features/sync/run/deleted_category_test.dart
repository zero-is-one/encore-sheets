import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// How a sync leaves something for later.
typedef Skip = ({Future<void> Function() sync, bool libraryOnly});

/// A category, alone or with its library, deleted on a device whose next
/// syncs leave that out: until it's settled, the other devices don't hear
/// that its scores have no values in it there.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  const mine = MusicLibrary.starterUid;
  final noDelete = Devices.usual.copyWith(delete: false);
  LeftOut library(SyncSide side) => (side: side, lane: Lane.groups, uid: mine);

  /// Syncs that leave the deletion for later. Those with `libraryOnly`
  /// leave only a whole library's: a category of one that stays is a change
  /// to it.
  Map<String, Skip> skips(SyncSide side) => {
    'library left out': (
      sync: () => d.sync(leftOut: [library(side)]),
      libraryOnly: false,
    ),
    'without deletions': (
      sync: () => d.sync(options: noDelete),
      libraryOnly: true,
    ),
    if (side == SyncSide.there)
      'one way without deletions': (
        sync: () => d.sync(
          options: noDelete.copyWith(direction: SyncDirection.toOther),
        ),
        libraryOnly: true,
      ),
  };

  /// What a deletes: the category, alone or with its library.
  final deletions = <String, void Function(String sort)>{
    'category': (sort) => d.lib.deleteCategory(mine, sort),
    'category and library': (sort) => d.lib
      ..deleteCategory(mine, sort)
      ..addLibrary('Band')
      ..deleteLibrary(mine),
  };

  late String sort;

  /// The category with the score's value in it, on devices [names].
  Future<void> sorted(Iterable<String> names) async {
    await d.on('a');
    await d.import();
    sort = d.lib.addCategory(mine, 'Instrument')!.uid;
    d.lib
      ..addCategoryValue(mine, sort, 'Piano')
      ..update(d.score.withCategory(sort, ['Piano']));
    await d.sync();
    for (final name in names) {
      await d.on(name);
      await d.sync();
    }
  }

  /// Syncs [names] in turn: the category is there with the score's value,
  /// or ([changed] false) gone with it.
  Future<void> settles(List<String> names, {required bool changed}) async {
    // Once more: that it is back is news to who never deleted it.
    for (final name in [...names, ...names.toSet()]) {
      await d.on(name);
      await d.sync();
    }
    for (final name in names.toSet()) {
      await d.on(name);
      expect((await d.sync()).report, (here: 0, there: 0, kept: 0));
      expect(
        d.score.valuesIn(sort),
        changed ? ['Piano'] : isEmpty,
        reason: name,
      );
      expect(
        [for (final c in d.lib.categoriesOf(mine)) ...c.values],
        changed ? unorderedEquals(['Piano', 'Tuba']) : isEmpty,
        reason: name,
      );
    }
  }

  for (final MapEntry(key: what, value: delete) in deletions.entries) {
    for (final MapEntry(key: how, value: skip) in skips(
      SyncSide.here,
    ).entries) {
      if (what == 'category' && skip.libraryOnly) continue;
      for (final changed in [true, false]) {
        test('$what deleted and sent, twice $how on the other'
            '${changed ? ', changed there' : ''}', () async {
          await sorted(['b']);
          await d.on('a');
          delete(sort);
          await d.sync();
          await d.on('b');
          if (changed) d.lib.addCategoryValue(mine, sort, 'Tuba');
          for (var i = 0; i < 2; i++) {
            d.lib.update(d.score.copyWith(composer: 'Composer $i'));
            await skip.sync();
            expect(d.score.valuesIn(sort), ['Piano']);
          }
          await settles(['b', 'a', 'b', 'a'], changed: changed);
        });
      }
    }

    for (final MapEntry(key: how, value: skip) in skips(
      SyncSide.there,
    ).entries) {
      if (what == 'category' && skip.libraryOnly) continue;
      test('$what deleted, twice $how, changed elsewhere between', () async {
        await sorted(['b']);
        await d.on('a');
        delete(sort);
        await skip.sync();
        await d.on('b');
        d.lib.addCategoryValue(mine, sort, 'Tuba');
        await d.sync();
        for (var i = 0; i < 2; i++) {
          await d.on('a');
          d.lib.update(d.score.copyWith(title: 'Title $i'));
          await skip.sync();
          await d.on('b');
          await d.sync();
          expect(d.score.valuesIn(sort), ['Piano']);
        }
        await settles(['a', 'b', 'a'], changed: true);
      });

      for (final (changed, order) in [
        (true, 'baba'),
        (true, 'cbaccba'),
        // b hears of a deletion once a has sent it.
        (false, 'abab'),
      ]) {
        test('$what deleted, twice $how, then $order'
            '${changed ? ', changed elsewhere' : ''}', () async {
          await sorted(['b', if (order.contains('c')) 'c']);
          await d.on('a');
          delete(sort);
          for (var i = 0; i < 2; i++) {
            d.lib.update(d.score.copyWith(title: 'Title $i'));
            await skip.sync();
          }
          await d.on('b');
          if (changed) d.lib.addCategoryValue(mine, sort, 'Tuba');
          await settles(order.split(''), changed: changed);
        });
      }
    }
  }
}
