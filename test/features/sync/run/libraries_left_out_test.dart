import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/sync/engine/plan_filter.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Syncs that leave setlists and libraries, or a part of what goes with
/// them, for later.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  const mine = MusicLibrary.starterUid;
  final noGroups = Devices.usual.copyWith(groups: false);
  final noDetails = Devices.usual.copyWith(details: false);
  const LeftOut libraryHere = (
    side: SyncSide.here,
    lane: Lane.groups,
    uid: mine,
  );
  const LeftOut libraryThere = (
    side: SyncSide.there,
    lane: Lane.groups,
    uid: mine,
  );

  late String sort;

  /// Category Instrument on devices a and b, with the score's Piano in it.
  Future<void> sorted() async {
    await d.on('a');
    await d.import();
    sort = d.lib.addCategory(mine, 'Instrument')!.uid;
    d.lib
      ..addCategoryValue(mine, sort, 'Piano')
      ..update(d.score.withCategory(sort, ['Piano']));
    await d.sync();
    await d.on('b');
    await d.sync();
  }

  Future<void> everywhere(void Function(String name) check) async {
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      check(name);
    }
    expect((await d.sync()).report, (here: 0, there: 0, kept: 0));
  }

  group('a category deleted on one device', () {
    /// How a, which deleted it, syncs first; and b.
    final ways = <String, (Future<void> Function(), Future<void> Function())>{
      'without libraries': (() => d.sync(options: noGroups), () async {}),
      'one way without libraries': (
        () => d.sync(
          options: noGroups.copyWith(
            direction: SyncDirection.toOther,
            rule: MergeRule.alwaysThis,
          ),
        ),
        () async {},
      ),
      'with the library left out': (
        () => d.sync(leftOut: [libraryThere]),
        () async {},
      ),
      'to a device without libraries': (
        () => d.sync(),
        () => d.sync(options: noGroups),
      ),
      'to a device that takes only the scores': (
        () => d.sync(),
        () => d.sync(
          options: noGroups.copyWith(
            direction: SyncDirection.toThis,
            rule: MergeRule.alwaysOther,
          ),
        ),
      ),
      'to a device that leaves the library out': (
        () => d.sync(),
        () => d.sync(leftOut: [libraryHere]),
      ),
    };
    for (final MapEntry(key: how, value: (first, second)) in ways.entries) {
      for (final changed in [true, false]) {
        test(
          '$how first ${changed ? 'comes back with the values it has on '
                    'the other' : 'takes its values along later'}',
          () async {
            await sorted();
            await d.on('a');
            d.lib
              ..deleteCategory(mine, sort)
              ..update(d.score.copyWith(title: 'New'));
            await first();
            await d.on('b');
            if (changed) d.lib.addCategoryValue(mine, sort, 'Tuba');
            await second();
            expect(d.score.valuesIn(sort), ['Piano']);
            // b hears of a deletion once a has sent it.
            if (!changed) {
              await d.on('a');
              await d.sync();
            }
            await everywhere((name) {
              expect(d.score.title, 'New');
              expect(
                d.score.valuesIn(sort),
                changed ? ['Piano'] : isEmpty,
                reason: name,
              );
              expect(
                [for (final c in d.lib.categoriesOf(mine)) ...c.values],
                changed ? ['Piano', 'Tuba'] : isEmpty,
                reason: name,
              );
            });
          },
        );
      }
    }

    test('comes back with its values, also when those come later', () async {
      await sorted();
      d.lib.addCategoryValue(mine, sort, 'Tuba');
      await d.sync();
      await d.on('a');
      d.lib.deleteCategory(mine, sort);
      await d.sync(
        options: noDetails.copyWith(
          direction: SyncDirection.toThis,
          rule: MergeRule.alwaysOther,
        ),
      );
      expect(d.lib.categoriesOf(mine), hasLength(1));
      await everywhere(
        (name) => expect(d.score.valuesIn(sort), ['Piano'], reason: name),
      );
    });

    for (final times in [1, 2]) {
      for (final changed in [true, false]) {
        test('and then its library, synced $times times without them, '
            '${changed ? 'comes back with' : 'takes along'} its '
            'values', () async {
          await sorted();
          await d.on('a');
          d.lib
            ..deleteCategory(mine, sort)
            ..addLibrary('Band')
            ..deleteLibrary(mine);
          for (var i = 0; i < times; i++) {
            await d.sync(options: noGroups);
          }
          await d.on('b');
          if (changed) {
            d.lib.addCategoryValue(mine, sort, 'Tuba');
          } else {
            await d.on('a');
            await d.sync();
          }
          await everywhere((name) {
            expect(
              d.score.valuesIn(sort),
              changed ? ['Piano'] : isEmpty,
              reason: name,
            );
            expect(
              [for (final c in d.lib.categoriesOf(mine)) ...c.values],
              changed ? ['Piano', 'Tuba'] : isEmpty,
              reason: name,
            );
          });
        });
      }
    }

    test('and then its library, comes back with its values', () async {
      await sorted();
      await d.on('a');
      d.lib
        ..addLibrary('Band')
        ..deleteCategory(mine, sort)
        ..deleteLibrary(mine);
      await d.on('b');
      d.lib.addCategoryValue(mine, sort, 'Tuba');
      await d.sync();
      await d.on('a');
      await d.sync();
      await everywhere(
        (name) => expect(d.score.valuesIn(sort), ['Piano'], reason: name),
      );
    });
  });

  group('a value a score still has stays in its category,', () {
    List<String> values() => d.lib.categoriesOf(mine).single.values;

    test('also when it was renamed and the score is left out', () async {
      await sorted();
      await d.on('a');
      d.lib.renameCategoryValue(mine, sort, 'Piano', 'Keys');
      final LeftOut there = (
        side: SyncSide.there,
        lane: Lane.details,
        uid: d.score.uid,
      );
      await d.sync(leftOut: [there]);
      // Nothing more to do but for that.
      final s = await d.sync(leftOut: [there]);
      expect(s.report, (here: 0, there: 0, kept: 0));
      await d.on('b');
      await d.sync();
      expect(d.score.valuesIn(sort), ['Piano']);
      expect(values(), unorderedEquals(['Keys', 'Piano']));

      await d.on('a');
      await d.sync();
      await d.on('b');
      await d.sync(
        leftOut: [(side: SyncSide.here, lane: Lane.details, uid: d.score.uid)],
      );
      expect(d.score.valuesIn(sort), ['Piano']);
      expect(values(), unorderedEquals(['Keys', 'Piano']));
      await everywhere((name) {
        expect(d.score.valuesIn(sort), ['Keys'], reason: name);
        expect(values(), ['Keys'], reason: name);
      });
    });

    test('also when the score was deleted and that is left out', () async {
      await sorted();
      await d.on('a');
      final uid = d.score.uid;
      d.lib
        ..trashScores([d.score.id])
        ..deleteCategoryValue(mine, sort, 'Piano')
        ..addCategoryValue(mine, sort, 'Tuba');
      await d.sync();
      await d.on('b');
      await d.sync(
        leftOut: [(side: SyncSide.here, lane: Lane.trash, uid: uid)],
      );
      expect(d.score.valuesIn(sort), ['Piano']);
      expect(values(), unorderedEquals(['Tuba', 'Piano']));
      await d.sync();
      expect(values(), ['Tuba']);
    });

    for (final rule in [MergeRule.newest, MergeRule.alwaysOther]) {
      test('also when details are not synced (${rule.name})', () async {
        await sorted();
        await d.on('a');
        d.lib.renameCategoryValue(mine, sort, 'Piano', 'Keys');
        await d.sync();
        await d.on('b');
        final o = noDetails.copyWith(rule: rule);
        for (var i = 0; i < 2; i++) {
          await d.sync(options: o);
          expect(d.score.valuesIn(sort), ['Piano']);
          expect(values(), unorderedEquals(['Keys', 'Piano']));
        }
      });
    }
  });

  test('a value taken off a score goes when libraries are never '
      'synced', () async {
    await d.on('a');
    await d.import();
    sort = d.lib.addCategory(mine, 'Instrument')!.uid;
    d.lib.update(d.score.withCategory(sort, ['Piano']));
    await d.sync(options: noGroups);
    await d.on('b');
    await d.sync(options: noGroups);
    d.lib.update(d.score.withCategory(sort, []));
    await d.sync(options: noGroups);
    await d.on('a');
    await d.sync(options: noGroups);
    expect(d.score.valuesIn(sort), isEmpty);
  });

  test('a library deleted by a device that syncs without them comes back '
      'with its scores and setlists', () async {
    await d.on('a');
    await d.import();
    final band = d.lib.addLibrary('Band').uid;
    d.lib
      ..setScoresInLibrary([d.score.id], band, on: true)
      ..saveSetlist(
        Setlist(
          id: '',
          name: 'Gig',
          meta: '',
          scoreIds: const [],
          library: band,
        ),
      );
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    d.lib.deleteLibrary(band);
    await d.sync(options: noGroups);
    await d.on('b');
    d.lib.renameLibrary(band, 'Big band');
    await d.sync(options: noGroups);
    await everywhere((name) {
      expect(d.score.libraries, unorderedEquals([mine, band]), reason: name);
      expect(d.lib.setlists.single.library, band, reason: name);
    });
  });
}
