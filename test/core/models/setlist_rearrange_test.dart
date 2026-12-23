import 'package:encore_sheets/core/models/setlist_rearrange.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:flutter_test/flutter_test.dart';

const _l = Setlist(id: 'x', name: 'X', meta: '', scoreIds: [10, 20, 30, 40]);

void main() {
  test('rearranged puts the slots in their new order', () {
    expect(_l.rearranged([2, 0, 1, 3]).scoreIds, [30, 10, 20, 40]);
  });

  test('rearranged drops slots left out', () {
    expect(_l.rearranged([0, 3]).scoreIds, [10, 40]);
  });

  test('empty slots keep their place and move up past removed scores', () {
    // Running order: 10, (empty), 20, 30, (empty), 40.
    final l = _l.copyWith(
      placeholders: [(index: 1, note: 'a'), (index: 4, note: 'b')],
      waiting: {4: 'uid'},
    );
    // Remove 20 (running index 2): the second empty slot moves up.
    final r = l.rearranged([0, 2, 3]);
    expect(r.scoreIds, [10, 30, 40]);
    expect([for (final p in r.placeholders) p.index], [1, 3]);
    expect(r.waiting, {3: 'uid'});
    expect(
      [for (final e in r.runningOrder) e.scoreId],
      [10, null, 30, null, 40],
    );
  });

  test('slotNear finds the closest slot holding a score', () {
    const l = Setlist(id: 'y', name: 'Y', meta: '', scoreIds: [1, 2, 1, 3, 1]);
    expect(l.slotNear(1, 3), 2);
    expect(l.slotNear(1, 4), 4);
    expect(l.slotNear(3, 0), 3);
    expect(l.slotNear(9, 0), -1);
  });

  test('sameOrderAs compares scores and empty slots only', () {
    expect(_l.sameOrderAs(_l.copyWith(name: 'Other')), isTrue);
    expect(_l.sameOrderAs(_l.rearranged([1, 0, 2, 3])), isFalse);
    expect(
      _l.sameOrderAs(_l.copyWith(placeholders: [(index: 0, note: '')])),
      isFalse,
    );
  });

  test('taking a score out keeps the empty slots in place', () {
    final lib = Library.shared = Library.sample();
    final l = lib.saveSetlist(
      const Setlist(
        id: 'new',
        name: 'x',
        meta: '',
        scoreIds: [1, 2, 3],
        placeholders: [(index: 2, note: 'TBC')],
      ),
    );
    lib.removeFromSetlist(l.id, 1);
    expect(
      [
        for (final e in lib.setlistById(l.id)!.runningOrder)
          e.scoreId ?? e.slot!.note,
      ],
      [2, 'TBC', 3],
    );
  });

  test('a duplicate has not been played', () {
    final lib = Library.shared = Library.sample();
    final l = lib.saveSetlist(
      Setlist(
        id: 'new',
        name: 'x',
        meta: '',
        scoreIds: const [1],
        playedAt: DateTime(2026),
      ),
    );
    expect(l.playedAt, isNotNull);
    expect(lib.duplicateSetlist(l).playedAt, isNull);
  });

  test('slotFrom follows a repeated score by which time it comes', () {
    const was = Setlist(id: 'y', name: 'Y', meta: '', scoreIds: [9, 1, 1, 2]);
    final now = was.rearranged([1, 2, 3]);
    expect(now.slotFrom(was, 1), 0);
    expect(now.slotFrom(was, 2), 1);
    expect(now.slotFrom(was, 0), -1);
    expect(now.slotFrom(was, 7), -1);
  });

  test('slotAfter is right after the piece that came before', () {
    expect(_l.rearranged([0, 1, 3]).slotAfter(_l, 2), 2);
    expect(_l.rearranged([0, 3]).slotAfter(_l, 2), 1);
    expect(_l.rearranged([1, 2, 3]).slotAfter(_l, 0), 0);
    expect(_l.rearranged([3, 1, 0]).slotAfter(_l, 2), 2);
  });
}
