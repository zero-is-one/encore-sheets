import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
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

    test('what a library that comes back held is there again when it was '
        'left out at first', () async {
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
      final gig = d.lib.setlists.single.uid;
      final uid = d.score.uid;
      // Left out by the device that deleted them, or by the other.
      for (final [first, last] in [
        ['b', 'a'],
        ['a', 'b'],
      ]) {
        await everywhere((_) {});
        await d.on('a');
        await d.sync();
        d.lib.deleteLibrary(band);
        await d.on('b');
        d.lib.renameLibrary(band, 'Big band, $last');
        await d.on(first);
        await d.sync();
        await d.on(last);
        for (var i = 0; i < 2; i++) {
          await d.sync(
            leftOut: [
              for (final side in SyncSide.values)
                for (final x in [uid, gig])
                  (side: side, lane: Lane.groups, uid: x),
            ],
          );
        }
        expect(d.lib.libraryByUid(band)?.name, 'Big band, $last');
        for (final name in [last, first, last]) {
          await d.on(name);
          await d.sync();
        }
        for (final name in ['a', 'b']) {
          await d.on(name);
          expect(d.score.libraries, unorderedEquals([mine, band]));
          expect(d.lib.setlists.single.library, band, reason: name);
        }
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
      await d.sync(
        leftOut: [
          for (final side in SyncSide.values)
            for (final uid in [band, for (final l in d.lib.setlists) l.uid])
              (side: side, lane: Lane.groups, uid: uid),
        ],
      );
      await d.on('b');
      d.lib.renameLibrary(band, 'Big band');
      await d.sync(
        leftOut: [
          for (final side in SyncSide.values)
            for (final uid in [band, for (final l in d.lib.setlists) l.uid])
              (side: side, lane: Lane.groups, uid: uid),
        ],
      );
      await everywhere((name) {
        expect(d.score.libraries, unorderedEquals([mine, band]), reason: name);
        expect(d.lib.setlists.single.library, band, reason: name);
      });
    }, skip: 'Until the merge core is replaced');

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
