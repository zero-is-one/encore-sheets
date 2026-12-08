import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/item_uid.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Library.shared = Library.sample());

  test('items saved before uids get the same uid on every device', () {
    final saved = {
      'scores': [
        {'id': 3, 'title': 'Minuet', 'addedAt': '2026-01-02T10:00:00.000'},
      ],
      'setlists': [
        {
          'id': 'set1',
          'name': 'Gig',
          'scoreIds': [3],
        },
      ],
    };
    final a = Library.fromJson(saved);
    final b = Library.fromJson(saved);
    expect(a.scores.single.uid, isNotEmpty);
    expect(a.scores.single.uid, b.scores.single.uid);
    expect(a.setlists.single.uid, b.setlists.single.uid);
    // A different score doesn't share it.
    final other = Library.fromJson({
      'scores': [
        {'id': 3, 'title': 'Minuet', 'addedAt': '2026-01-05T10:00:00.000'},
      ],
    });
    expect(other.scores.single.uid, isNot(a.scores.single.uid));
  });

  test('uids and edit times survive saving', () {
    final lib = Library.shared;
    final s = lib.scores.first;
    lib.update(s.copyWith(title: 'Renamed'));
    final back = Library.fromJson(lib.toJson());
    final r = back.byId(s.id);
    expect(r.uid, s.uid);
    expect(r.updatedAt, isNotNull);
    expect(r.title, 'Renamed');
  });

  test('editing keeps the uid, even when the score is rebuilt', () {
    final lib = Library.shared;
    final s = lib.scores.first;
    lib.update(Score(id: s.id, title: 'Rebuilt'));
    expect(lib.byId(s.id).uid, s.uid);
  });

  test('new scores and setlists get new uids; duplicates too', () {
    final lib = Library.shared;
    lib.add(Score(id: lib.nextScoreId, title: 'New'));
    final added = lib.scores.first;
    expect(added.uid, hasLength(36));
    expect(lib.scores.where((s) => s.uid == added.uid), hasLength(1));

    final l = lib.saveSetlist(
      const Setlist(id: 'new', name: 'Fresh', meta: '', scoreIds: []),
    );
    expect(l.uid, hasLength(36));
    final copy = lib.duplicateSetlist(l);
    expect(copy.uid, isNot(l.uid));

    // An editor rebuilding the setlist keeps its uid.
    final saved = lib.saveSetlist(
      Setlist(id: l.id, name: 'Renamed', meta: '', scoreIds: const []),
    );
    expect(saved.uid, l.uid);
    expect(saved.updatedAt, isNotNull);
  });

  test('erasing and deleting leave tombstones that are saved', () {
    final lib = Library.shared;
    final s = lib.scores.first;
    final l = lib.setlists.first;
    lib
      ..trashScores([s.id])
      ..emptyTrash()
      ..deleteSetlist(l.id);
    final back = Library.fromJson(lib.toJson());
    expect(back.erasedScores.keys, contains(s.uid));
    expect(back.deletedSetlists.keys, [l.uid]);
  });

  test('undoing a setlist delete puts it back in place, without its '
      'tombstone, as an edit', () {
    final lib = Library.shared;
    final order = [for (final l in lib.setlists) l.id];
    final l = lib.setlists[1];
    lib.activeSetlistId = l.id;
    final deleted = lib.deleteSetlists([l.id]);
    expect(lib.setlistById(l.id), isNull);
    expect(lib.deletedSetlists.keys, [l.uid]);
    expect(lib.activeSetlistId, isNull);

    lib.restoreSetlists(deleted);
    expect([for (final x in lib.setlists) x.id], order);
    expect(lib.deletedSetlists, isEmpty);
    expect(lib.activeSetlistId, l.id);
    expect(lib.setlistById(l.id)!.updatedAt, isNotNull);
  });

  test('recovering from the Trash counts as an edit', () {
    final lib = Library.shared;
    final t = lib.trash.first;
    lib.recover(t.score.id);
    final r = lib.byId(t.score.id);
    expect(r.updatedAt!.isAfter(t.deletedAt), isTrue);
  });

  test('newUid looks like a UUID and differs each time', () {
    final a = newUid();
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(a),
      isTrue,
    );
    expect(newUid(), isNot(a));
  });
}
