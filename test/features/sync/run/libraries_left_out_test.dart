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
