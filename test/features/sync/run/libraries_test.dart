import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/sync/engine/plan_filter.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Libraries, their categories, and the scores in them, synced between
/// devices.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  const mine = MusicLibrary.starterUid;

  test('devices that sorted their scores alike share the categories from '
      'their first sync on', () async {
    await d.on('a');
    final piano = d.lib.addCategory(mine, 'Instrument')!;
    d.lib.addCategoryValue(mine, piano.uid, 'Piano');
    await d.sync();

    await d.on('b');
    await d.import(101);
    final harp = d.lib.addCategory(mine, 'instrument')!;
    d.lib
      ..addCategoryValue(mine, harp.uid, 'Harp')
      ..update(d.score.withCategory(harp.uid, ['Harp']))
      ..renameLibrary(mine, 'Band');
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      final l = d.lib.libraries.single;
      expect(l.name, 'Band', reason: name);
      expect(l.categories.single.uid, piano.uid);
      expect(l.categories.single.values, unorderedEquals(['Piano', 'Harp']));
      expect(d.score.categories, {
        piano.uid: ['Harp'],
      });
    }

    // Changed on both, a value taken out on one.
    d.lib.addCategory(mine, 'Mood');
    await d.on('a');
    d.lib.deleteCategoryValue(mine, piano.uid, 'Piano');
    for (final name in ['a', 'b', 'a']) {
      await d.on(name);
      await d.sync();
    }
    final cats = d.lib.libraries.single.categories;
    expect(cats.map((c) => c.name), ['instrument', 'Mood'], reason: '$cats');
    expect(cats.first.values, ['Harp']);
  });

  test('categories of the same name are one, also when the library was left '
      'out of the first sync', () async {
    await d.on('a');
    d.lib.addCategory(mine, 'Instrument');
    await d.sync();
    await d.on('b');
    await d.import();
    d.lib.addCategory(mine, 'Instrument');
    await d.sync(
      leftOut: [
        for (final side in SyncSide.values)
          (side: side, lane: Lane.groups, uid: mine),
      ],
    );
    expect(d.lib.categoriesOf(mine), hasLength(1));
    await d.sync();
    expect(d.lib.categoriesOf(mine), hasLength(1));
  });

  test('a score in the Trash keeps its values when their category becomes '
      "the other device's", () async {
    await d.on('a');
    d.lib.addCategory(mine, 'Instrument');
    await d.sync();
    await d.on('b');
    await d.import();
    final own = d.lib.addCategory(mine, 'Instrument')!;
    d.lib
      ..addCategoryValue(mine, own.uid, 'Harp')
      ..update(d.score.withCategory(own.uid, ['Harp']))
      ..trashScores([d.score.id]);
    await d.sync();
    final now = d.lib.categoriesOf(mine).single.uid;
    expect(now, isNot(own.uid));
    // Also once the app was closed.
    await d.on('b');
    d.lib.recover(d.lib.trash.single.score.id);
    expect(d.score.valuesIn(now), ['Harp']);
  });

  group('changed on two devices between syncs,', () {
    late String band;
    late String choir;

    /// Two libraries on both devices, "b" the one in use after [onA].
    Future<void> both(void Function() onA) async {
      await d.on('a');
      await d.import();
      band = d.lib.addLibrary('Band').uid;
      choir = d.lib.addLibrary('Choir').uid;
      final sort = d.lib.addCategory(mine, 'Instrument')!;
      d.lib
        ..addCategoryValue(mine, sort.uid, 'Piano')
        ..update(d.score.withCategory(sort.uid, ['Piano']));
      await d.sync();
      await d.on('b');
      await d.sync();
      await d.on('a');
      onA();
      await d.sync();
      await d.on('b');
    }

    Future<void> everywhere(void Function(String name) check) async {
      for (final name in ['b', 'a', 'b']) {
        await d.on(name);
        await d.sync();
        check(name);
      }
    }

    test('a score is in every library it was put in', () async {
      await both(() => d.lib.setScoresInLibrary([d.score.id], band, on: true));
      d.lib.setScoresInLibrary([d.score.id], choir, on: true);
      await everywhere((name) {
        expect(
          d.score.libraries,
          unorderedEquals([mine, band, choir]),
          reason: name,
        );
      });
      // Taken out on one, and out of another on the other.
      d.lib.setScoresInLibrary([d.score.id], band, on: false);
      await d.on('a');
      d.lib.setScoresInLibrary([d.score.id], mine, on: false);
      await d.sync();
      await everywhere(
        (name) => expect(d.score.libraries, [choir], reason: name),
      );
    });

    test('setlist folders made on both are all there', () async {
      await both(() {
        d.lib
          ..switchLibrary(band)
          ..addSetlistFolder('', 'Gigs');
      });
      d.lib
        ..switchLibrary(band)
        ..addSetlistFolder('', 'Church');
      await everywhere(
        (name) => expect(d.lib.libraryByUid(band)!.folders.kept, {
          'Gigs',
          'Church',
        }, reason: name),
      );
    });

    test('nothing stays in a library that was deleted', () async {
      await both(() => d.lib.deleteLibrary(band));
      d.lib.switchLibrary(band);
      await d.import(101);
      d.lib.saveSetlist(
        Setlist(
          id: '',
          name: 'Gig',
          meta: '',
          scoreIds: const [],
          library: band,
        ),
      );
      Score fresh() => d.byTitle('Piece 101');
      expect(fresh().libraries, [band]);
      for (final name in ['b', 'a', 'b']) {
        await d.on(name);
        final s = await d.sync();
        if (name != 'b') expect(s.report!.there, 0);
        expect(d.lib.libraryByUid(band), isNull, reason: name);
        expect(fresh().libraries, isEmpty, reason: name);
        expect(d.lib.setlists.single.library, isEmpty, reason: name);
      }
      expect((await d.sync()).report, (here: 0, there: 0, kept: 0));
    });

    test('a score moved to a library that does not come along stays in the '
        'one it is in there', () async {
      late String big;
      late String gig;
      await both(() {
        big = d.lib.addLibrary('Big band').uid;
        d.lib
          ..setScoresInLibrary([d.score.id], big, on: true)
          ..setScoresInLibrary([d.score.id], mine, on: false)
          ..saveSetlist(
            Setlist(
              id: '',
              name: 'Gig',
              meta: '',
              scoreIds: const [],
              library: band,
            ),
          );
        gig = d.lib.setlists.single.uid;
      });
      final noNew = Devices.usual.copyWith(addNew: false);
      expect(d.score.libraries, [mine]);
      for (var i = 0; i < 2; i++) {
        await d.sync(options: noNew);
        expect(d.lib.libraryByUid(big), isNull);
        expect(d.score.libraries, contains(mine));
      }
      expect((await d.sync(options: noNew)).report!.here, 0);
      // Once that comes, it's only there; and so for a setlist.
      await d.sync();
      expect(d.score.libraries, [big]);
      await d.on('a');
      final jazz = d.lib.addLibrary('Jazz').uid;
      d.lib.moveSetlistToLibrary(d.lib.setlistByUid(gig)!.id, jazz);
      await d.sync();
      await d.on('b');
      await d.sync(options: noNew);
      expect(d.lib.setlistByUid(gig)!.library, band);
      await d.sync();
      expect(d.lib.setlistByUid(gig)!.library, jazz);
    });

    test('a library deleted on one and renamed on the other comes back with '
        'its scores and setlists', () async {
      await both(() {});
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
      // The deletion is synced first, then the new name.
      for (final [first, last] in [
        ['a', 'b'],
        ['b', 'a'],
      ]) {
        await d.on(first);
        await d.sync();
        await d.on(last);
        await d.sync();
        await d.on('a');
        d.lib.deleteLibrary(band);
        await d.on('b');
        d.lib.renameLibrary(band, 'Big band, $last');
        for (final name in [first, last, first, last]) {
          await d.on(name);
          await d.sync();
        }
        for (final name in ['a', 'b']) {
          await d.on(name);
          expect(d.lib.libraryByUid(band)?.name, 'Big band, $last');
          expect(d.score.libraries, unorderedEquals([mine, band]));
          expect(d.lib.setlists.single.library, band);
        }
      }
    });

    test('a category deleted on one and changed on the other comes back with '
        'the values of its scores', () async {
      await both(() {});
      for (final [first, last] in [
        ['a', 'b'],
        ['b', 'a'],
      ]) {
        for (final deletedFirst in [true, false]) {
          for (final name in [first, last, first, last]) {
            await d.on(name);
            await d.sync();
          }
          final sort = d.lib.categoriesOf(mine).single;
          final value = 'Tuba, $first, $deletedFirst';
          Future<void> delete() async {
            await d.on('a');
            d.lib.deleteCategory(mine, sort.uid);
          }

          if (deletedFirst) await delete();
          await d.on('b');
          d.lib.addCategoryValue(mine, sort.uid, value);
          if (!deletedFirst) await delete();
          for (final name in [first, last, first, last]) {
            await d.on(name);
            await d.sync();
          }
          for (final name in ['a', 'b']) {
            await d.on(name);
            final now = d.lib.categoriesOf(mine).single;
            expect(now.values, containsAll(['Piano', value]), reason: name);
            expect(d.score.valuesIn(sort.uid), ['Piano'], reason: name);
          }
        }
      }
    });

    test('what a library or category that comes back held is there again '
        'when it was left out at first', () async {
      late String sort;
      await both(() {});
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
      sort = d.lib.categoriesOf(mine).single.uid;
      final gig = d.lib.setlists.single.uid;
      final uid = d.score.uid;
      final some = Devices.usual.copyWith(details: false);
      // Left out by the device that deleted them, or by the other.
      for (final [first, last] in [
        ['b', 'a'],
        ['a', 'b'],
      ]) {
        await everywhere((_) {});
        await d.on('a');
        await d.sync();
        d.lib
          ..deleteLibrary(band)
          ..deleteCategory(mine, sort);
        await d.on('b');
        d.lib
          ..renameLibrary(band, 'Big band, $last')
          ..addCategoryValue(mine, sort, 'Tuba, $last');
        await d.on(first);
        await d.sync();
        await d.on(last);
        for (var i = 0; i < 2; i++) {
          await d.sync(
            options: some,
            leftOut: [
              for (final side in SyncSide.values)
                for (final x in [uid, gig])
                  (side: side, lane: Lane.groups, uid: x),
            ],
          );
        }
        expect(d.lib.libraryByUid(band)?.name, 'Big band, $last');
        expect(d.lib.categoriesOf(mine), hasLength(1));
        for (final name in [last, first, last]) {
          await d.on(name);
          await d.sync();
        }
        for (final name in ['a', 'b']) {
          await d.on(name);
          expect(d.score.libraries, unorderedEquals([mine, band]));
          expect(d.lib.setlists.single.library, band, reason: name);
          expect(d.score.valuesIn(sort), ['Piano'], reason: name);
        }
      }
    });

    test('a new score whose library is left out is in one there, until its '
        'own comes', () async {
      await both(() {});
      // Left out by the device that has it, or by the one it goes to.
      for (final by in ['a', 'b']) {
        await d.on('a');
        final big = d.lib.addLibrary('Big band, $by').uid;
        final uid = (await d.import(by == 'a' ? 101 : 102)).uid;
        final id = d.lib.scoreByUid(uid)!.id;
        for (final l in [...d.lib.libraries]) {
          d.lib.setScoresInLibrary([id], l.uid, on: l.uid == big);
        }
        List<LeftOut> left(SyncSide side) => [
          (side: side, lane: Lane.groups, uid: big),
        ];
        Set<String> shown() => {
          for (final l in d.lib.scoreByUid(uid)!.libraries)
            if (d.lib.libraryByUid(l) != null) l,
        };
        await d.sync(leftOut: by == 'a' ? left(SyncSide.there) : const []);
        await d.on('b');
        for (var i = 0; i < 3; i++) {
          final done = await d.sync(
            leftOut: by == 'b' ? left(SyncSide.here) : const [],
          );
          if (i > 0) expect(done.report!.here, 0);
          expect(shown(), hasLength(1), reason: '$by $i');
          expect(shown(), isNot(contains(big)));
        }
        for (final name in ['a', 'b', 'a', 'b']) {
          await d.on(name);
          await d.sync();
        }
        for (final name in ['a', 'b']) {
          await d.on(name);
          expect(d.lib.scoreByUid(uid)!.libraries, [big], reason: name);
        }
      }
    });

    test('a library whose deletion is left out keeps its scores', () async {
      await both(() => d.lib.setScoresInLibrary([d.score.id], band, on: true));
      d.lib.saveSetlist(
        Setlist(
          id: '',
          name: 'Gig',
          meta: '',
          scoreIds: const [],
          library: band,
        ),
      );
      await d.sync();
      await d.on('a');
      await d.sync();
      d.lib.deleteLibrary(band);
      await d.sync();
      await d.on('b');
      final session = SyncSession(d.folder(), Devices.usual);
      addTearDown(session.dispose);
      await session.prepare();
      await session.setLeftOut([
        (side: SyncSide.here, lane: Lane.groups, uid: band),
      ], out: true);
      expect(session.preview!.here.ops, isEmpty);
      // Nor when deleting is off.
      await d.sync(options: Devices.usual.copyWith(delete: false));
      expect(d.score.libraries, contains(band));
      expect(d.lib.setlists.single.library, band);
      await d.sync();
      expect(d.score.libraries, [mine]);
      expect(d.lib.setlists.single.library, isEmpty);
    });

    test('a value renamed on one and given to a score on the other stays in '
        'its category', () async {
      late String sort;
      await both(() {
        sort = d.lib.categoriesOf(mine).single.uid;
        d.lib.renameCategoryValue(mine, sort, 'Piano', 'Keys');
      });
      final other = await d.import(101);
      d.lib.update(d.lib.byId(other.id).withCategory(sort, ['Piano']));
      await everywhere((name) {
        expect(
          [for (final s in d.lib.scores) s.valuesIn(sort).single],
          unorderedEquals(['Keys', 'Piano']),
          reason: name,
        );
        expect(
          d.lib.categoriesOf(mine).single.values,
          unorderedEquals(['Keys', 'Piano']),
          reason: name,
        );
      });
      // Not once no score has it.
      d.lib.deleteCategoryValue(mine, sort, 'Piano');
      await everywhere(
        (name) => expect(d.lib.categoriesOf(mine).single.values, ['Keys']),
      );
    });

    test('a score keeps its new title when a value it has is '
        'renamed', () async {
      await both(() => d.lib.update(d.score.copyWith(title: 'New')));
      final sort = d.lib.categoriesOf(mine).single.uid;
      d.lib.renameCategoryValue(mine, sort, 'Piano', 'Keys');
      await everywhere((name) {
        expect(d.score.title, 'New', reason: name);
        expect(d.score.valuesIn(sort), ['Keys'], reason: name);
        expect(d.lib.categoriesOf(mine).single.values, ['Keys']);
      });
    });
  });
}
