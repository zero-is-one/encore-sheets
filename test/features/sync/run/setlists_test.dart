import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Setlists synced between devices.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  /// Titles in the running order of the only setlist.
  List<String> order() => [
    for (final e in d.lib.setlists.single.runningOrder)
      e.scoreId == null ? '-' : d.lib.byId(e.scoreId!).title,
  ];

  Future<void> gig(List<int> pieces) async {
    final ids = [for (final p in pieces) (await d.import(p)).id];
    d.lib.saveSetlist(Setlist(id: '', name: 'Gig', meta: '', scoreIds: ids));
  }

  test('a score that comes back after it was erased is in its setlists '
      'again', () async {
    await d.on('a');
    await gig([101, 102, 103]);
    final whole = order();
    await d.sync();
    await d.on('b');
    await d.sync();

    await d.on('a');
    d.lib.trashScores([d.byTitle(whole[1]).id]);
    d.lib.emptyTrash();
    expect(order(), [whole[0], whole[2]]);
    await d.sync();
    // Meanwhile it was edited on the other device.
    await d.on('b');
    d.lib.update(d.byTitle(whole[1]).copyWith(composer: 'Bach'));
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(order(), whole, reason: name);
    }
  });

  test('it comes back into a setlist put in another order meanwhile', () async {
    await d.on('a');
    await gig([101, 102, 103]);
    final [x, y, z] = order();
    await d.sync();
    await d.on('b');
    await d.sync();
    d.lib.update(d.byTitle(y).copyWith(composer: 'Bach'));

    await d.on('a');
    d.lib.trashScores([d.byTitle(y).id]);
    d.lib.emptyTrash();
    final list = d.lib.setlists.single;
    d.lib.saveSetlist(list.copyWith(scoreIds: list.scoreIds.reversed.toList()));
    await d.sync();
    await d.on('b');
    d.lib.update(d.byTitle(y).copyWith(composer: 'J. S. Bach'));
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(order(), [z, x, y], reason: name);
    }
  });
}
