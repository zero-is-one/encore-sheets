import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Scores and setlists that come back after they were deleted.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  /// A score in a setlist, on devices a and b.
  Future<void> onBoth() async {
    await d.on('a');
    final s = await d.import();
    d.lib.saveSetlist(Setlist(id: '', name: 'Gig', meta: '', scoreIds: [s.id]));
    await d.sync();
    await d.on('b');
    await d.sync();
  }

  Future<void> expectBoth(List<String> devices) async {
    for (final name in devices) {
      await d.on(name);
      await d.sync();
      expect(d.lib.scores, hasLength(1), reason: name);
      expect(d.lib.setlists, hasLength(1), reason: name);
      expect(d.lib.setlists.single.scoreIds, [d.score.id], reason: name);
    }
  }

  test('recovered on one device after another, whose clock is ahead, deleted '
      'them', () async {
    await onBoth();
    await d.on('a');
    final ahead = DateTime.now().add(const Duration(hours: 1));
    d.lib
      ..trashSyncedScore(d.score.uid, ahead)
      ..trashSyncedSetlist(d.lib.setlists.single.uid, ahead)
      ..syncApplied();
    await d.sync();
    await d.on('b');
    await d.sync();
    expect(d.lib.scores, isEmpty);
    expect(d.lib.setlists, isEmpty);
    d.lib
      ..recover(d.lib.trash.single.score.id)
      ..recoverSetlist(d.lib.trashedSetlists.single.setlist.id);
    await expectBoth(['b', 'a', 'b']);
  });

  test('recovered and changed back to what it was', () async {
    await onBoth();
    d.lib.trashScores([d.score.id]);
    await d.sync();
    await d.on('a');
    await d.sync();
    expect(d.lib.scores, isEmpty);
    d.lib
      ..recover(d.lib.trash.single.score.id)
      ..update(d.score.copyWith(composer: 'Bach'))
      ..update(d.score.copyWith(composer: ''));
    await expectBoth(['a', 'b', 'a']);
  });

  test('brought back by merging a backup', () async {
    await onBoth();
    final before = await d.snapshot();
    d.lib
      ..trashScores([d.score.id])
      ..deleteSetlist(d.lib.setlists.single.id);
    await d.sync();
    await d.on('a');
    await d.sync();
    expect(d.lib.scores, isEmpty);
    await d.on('b');
    await d.merge(before);
    await expectBoth(['b', 'a', 'b']);
  });

  test(
    'recovering is no edit: what another device changed since stays',
    () async {
      await onBoth();
      d.lib
        ..trashScores([d.score.id])
        ..deleteSetlist(d.lib.setlists.single.id);
      await d.sync();
      await d.on('a');
      await d.sync();
      d.lib
        ..recover(d.lib.trash.single.score.id)
        ..recoverSetlist(d.lib.trashedSetlists.single.setlist.id)
        ..update(d.score.copyWith(composer: 'Bach'))
        ..saveSetlist(d.lib.setlists.single.copyWith(notes: 'Capo 2'));
      await d.sync();
      // The other device recovers its own copies, before it hears of that.
      await d.on('b');
      d.lib
        ..recover(d.lib.trash.single.score.id)
        ..recoverSetlist(d.lib.trashedSetlists.single.setlist.id);
      await expectBoth(['b', 'a', 'b']);
      expect(d.score.composer, 'Bach');
      expect(d.lib.setlists.single.notes, 'Capo 2');
    },
  );
}
