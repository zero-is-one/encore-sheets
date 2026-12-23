import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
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
