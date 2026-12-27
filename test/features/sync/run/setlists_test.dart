import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_note.dart';
import 'package:encore_sheets/core/models/setlist_rearrange.dart';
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

  test('a finished sync says how much each side has now', () async {
    await d.on('a');
    await gig([101, 102, 103]);
    var s = await d.sync();
    expect((s.hereScores, s.hereSetlists), (3, 1));
    expect((s.thereScores, s.thereSetlists), (3, 1));
    d.lib.trashScores([d.lib.scores.first.id]);
    d.lib.deleteSetlist(d.lib.setlists.single.id);
    s = await d.sync();
    expect((s.hereScores, s.hereSetlists), (2, 0));
    expect((s.thereScores, s.thereSetlists), (2, 0));
  });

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

  test('but not in one it was taken out of before', () async {
    await d.on('a');
    await gig([101, 102, 103]);
    final [x, y, z] = order();
    // Twice in it; one of them goes on its own first.
    var list = d.lib.setlists.single;
    d.lib.saveSetlist(
      list.copyWith(scoreIds: [...list.scoreIds, d.byTitle(z).id]),
    );
    await d.sync();
    await d.on('b');
    await d.sync();

    await d.on('a');
    list = d.lib.setlists.single;
    d.lib.removeFromSetlist(list.id, d.byTitle(y).id);
    // Out and in again: that's no removal.
    d.lib.removeFromSetlist(list.id, d.byTitle(x).id);
    d.lib.addToSetlist(list.id, [d.byTitle(x).id]);
    list = d.lib.setlists.single;
    expect(order(), [z, z, x]);
    d.lib.saveSetlist(list.copyWith(scoreIds: list.scoreIds.sublist(1)));
    d.lib.trashScores([
      for (final title in [x, y, z]) d.byTitle(title).id,
    ]);
    d.lib.emptyTrash();
    // Meanwhile they were edited on the other device.
    await d.on('b');
    for (final title in [x, y, z]) {
      d.lib.update(d.byTitle(title).copyWith(composer: 'Bach'));
    }
    for (final name in ['b', 'a', 'b', 'a']) {
      await d.on(name);
      await d.sync();
    }
    for (final name in ['b', 'a']) {
      await d.on(name);
      expect(d.lib.scores, hasLength(3), reason: name);
      expect(order(), unorderedEquals([z, x]), reason: name);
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

  test('its notes and those of an empty slot stay when it is renamed and put '
      'in another order elsewhere', () async {
    await d.on('a');
    await gig([101, 102]);
    var list = d.lib.setlists.single;
    d.lib.saveSetlist(
      list.copyWith(
        placeholders: const [
          (index: 1, note: 'Encore'),
          (index: 3, note: 'Pause'),
        ],
      ),
    );
    await d.sync();
    await d.on('b');
    await d.sync();
    list = d.lib.setlists.single;
    // The one renamed is the older change, then the newer.
    for (final renamedOn in ['a', 'b']) {
      final name = 'Gig by $renamedOn';
      final notes = 'Doors at 7, $renamedOn';
      final slot = 'Pause, $renamedOn';
      for (final device in ['a', 'b']) {
        await d.on(device);
        list = d.lib.setlists.single;
        final p = list.placeholders;
        d.lib.saveSetlist(
          device == renamedOn
              ? list.copyWith(
                  name: name,
                  scoreIds: [...list.scoreIds.reversed],
                  placeholders: [
                    for (final p in p) (index: 3 - p.index, note: p.note),
                  ],
                )
              : list.copyWith(
                  notes: notes,
                  placeholders: [
                    for (final p in p)
                      p.note == 'Encore' ? p : (index: p.index, note: slot),
                  ],
                ),
        );
      }
      for (final device in ['a', 'b', 'a', 'b']) {
        await d.on(device);
        await d.sync();
      }
      for (final device in ['a', 'b']) {
        await d.on(device);
        list = d.lib.setlists.single;
        expect((list.name, list.notes), (name, notes));
        expect(
          [for (final e in list.runningOrder) e.slot?.note ?? '-'],
          renamedOn == 'a'
              ? [slot, '-', 'Encore', '-']
              : ['-', 'Encore', '-', slot],
        );
      }
    }
  });

  test('empty slots swapped on one device stay so when it is renamed on '
      'another', () async {
    await d.on('a');
    await gig([101]);
    void slots(List<String> notes) => d.lib.saveSetlist(
      d.lib.setlists.single.copyWith(
        placeholders: [
          for (final (i, n) in notes.indexed) (index: i + 1, note: n),
        ],
      ),
    );
    slots(['Pause', 'Encore']);
    await d.sync();
    await d.on('b');
    await d.sync();
    // The renaming is the older change, then the newer; the second time a
    // note changes too.
    for (final (renamedOn, swapped) in [
      ('a', ['Encore', 'Pause']),
      ('b', ['Pause', 'Encore, twice']),
    ]) {
      final name = 'Gig by $renamedOn';
      for (final device in ['a', 'b']) {
        await d.on(device);
        device == renamedOn
            ? d.lib.saveSetlist(d.lib.setlists.single.copyWith(name: name))
            : slots(swapped);
      }
      for (final device in ['a', 'b', 'a', 'b']) {
        await d.on(device);
        await d.sync();
      }
      for (final device in ['a', 'b']) {
        await d.on(device);
        final list = d.lib.setlists.single;
        expect(list.name, name, reason: device);
        expect([for (final p in list.placeholders) p.note], swapped);
      }
    }
  });

  test('it comes back between two places of the same score', () async {
    await d.on('a');
    await gig([101, 102]);
    var list = d.lib.setlists.single;
    final [x, y] = list.scoreIds;
    d.lib.saveSetlist(list.copyWith(scoreIds: [x, y, x]));
    final whole = order();
    await d.sync();
    await d.on('b');
    await d.sync();

    await d.on('a');
    d.lib.trashScores([d.byTitle(whole[1]).id]);
    d.lib.emptyTrash();
    list = d.lib.setlists.single;
    d.lib.saveSetlist(list.copyWith(name: 'Late gig'));
    await d.sync();
    await d.on('b');
    d.lib.update(d.byTitle(whole[1]).copyWith(composer: 'Bach'));
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(order(), whole, reason: name);
      expect(d.lib.setlists.single.name, 'Late gig');
    }
  });

  test('a song added stays when the folder is renamed on another '
      'device', () async {
    const i = 0;
    final options = Devices.usual;
    {
      await d.on('a$i');
      final ids = [
        for (final p in [101, 102]) (await d.import(p)).id,
      ];
      d.lib.saveSetlist(
        Setlist(
          id: '',
          name: 'Gig $i',
          meta: '',
          folder: 'Old',
          scoreIds: ids.take(1).toList(),
        ),
      );
      Setlist gig() => d.lib.setlists.firstWhere((l) => l.name == 'Gig $i');
      await d.sync(options: options);
      await d.on('b$i');
      await d.sync(options: options);
      await d.on('a$i');
      d.lib.saveSetlist(gig().copyWith(scoreIds: ids));
      await d.sync(options: options);
      await d.on('b$i');
      expect(d.lib.renameSetlistFolder('Old', 'New $i'), isTrue);
      for (final name in ['b$i', 'a$i', 'b$i']) {
        await d.on(name);
        await d.sync(options: options);
        expect(gig().scoreIds, hasLength(2), reason: name);
        expect(gig().folder, 'New $i', reason: name);
      }
      d.lib.deleteSetlist(gig().id);
      await d.sync(options: options);
    }
  });

  test('notes made on two devices are all kept, on their pieces', () async {
    await d.on('a');
    await gig([101, 102, 103]);
    await d.sync();
    await d.on('b');
    await d.sync();

    void note(int id, String text, [int? slot]) {
      final l = d.lib.setlists.single;
      d.lib.saveSetlist(
        l.copyWith(
          stickies: [
            ...l.stickies,
            SetlistNote(
              id: id,
              text: text,
              place: slot == null ? null : l.placeAt(slot),
            ),
          ],
        ),
      );
    }

    await d.on('a');
    final titles = order();
    note(1, 'Capo 2', 1);
    note(2, 'Black shirts');
    await d.on('b');
    note(3, 'Segue', 2);
    // Its notes go with the piece moved here.
    final l = d.lib.setlists.single;
    d.lib.saveSetlist(l.rearranged([2, 0, 1]));

    Map<String, String> notes() {
      final l = d.lib.setlists.single;
      return {
        for (final n in l.stickies)
          n.text: n.place == null ? '' : order()[l.slotOfPlace(n.place!)],
      };
    }

    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
    }
    for (final name in ['a', 'b']) {
      await d.on(name);
      expect(order(), [titles[2], titles[0], titles[1]], reason: name);
      expect(notes(), {
        'Capo 2': titles[1],
        'Black shirts': '',
        'Segue': titles[2],
      }, reason: name);
    }

    // Deleted on one, it goes from the other.
    await d.on('a');
    final now = d.lib.setlists.single;
    d.lib.saveSetlist(
      now.copyWith(
        stickies: [
          for (final n in now.stickies)
            if (n.id != 1) n,
        ],
      ),
    );
    await d.sync();
    await d.on('b');
    await d.sync();
    expect(notes().keys, unorderedEquals(['Black shirts', 'Segue']));
  });
}
