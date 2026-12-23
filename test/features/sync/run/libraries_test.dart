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
}
