import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Library lib;
  setUp(() => lib = Library.shared = Library.sample());

  Setlist made({List<int>? ids, String folder = ''}) => lib.saveSetlist(
    Setlist(
      id: 'new',
      name: 'Gig',
      meta: 'Apr 12',
      scoreIds: ids ?? const [1, 2, 1],
      folder: folder,
      notes: 'Bring the capo',
      placeholders: const [(index: 1, note: 'Hymn TBC')],
    ),
  );

  List<Object?> order(Setlist l) => [
    for (final e in l.runningOrder) e.scoreId ?? e.slot!.note,
  ];

  test('a recovered setlist is complete, and stays though it was deleted', () {
    final l = made(folder: 'Weddings');
    lib.deleteSetlist(l.id);
    expect(lib.setlistById(l.id), isNull);
    final deletedAt = lib.trashedSetlists.single.deletedAt;

    lib.recoverSetlist(l.id);
    final back = lib.setlistById(l.id)!;
    expect(order(back), [1, 'Hymn TBC', 2, 1]);
    expect(
      (back.uid, back.name, back.meta, back.notes, back.folder),
      (l.uid, 'Gig', 'Apr 12', 'Bring the capo', 'Weddings'),
    );
    expect(back.updatedAt, l.updatedAt);
    expect(lib.recoveredSetlists[l.uid]!.isAfter(deletedAt), isTrue);
    expect(lib.trashedSetlists, isEmpty);
  });

  test('scores deleted meanwhile keep their places until erased', () {
    final l = made();
    lib
      ..deleteSetlist(l.id)
      ..trashScores([2])
      ..recoverSetlist(l.id);
    expect(order(lib.setlistById(l.id)!), [1, 'Hymn TBC', 2, 1]);
  });

  test('a score erased while the setlist waits leaves it, empty slots '
      'stay', () {
    final l = made();
    lib
      ..trashScores([1])
      ..deleteSetlist(l.id);
    // The score went first: past its 30 days before the setlist is.
    final j = lib.toJson();
    for (final t in (j['trash']! as List).cast<Map<String, Object?>>()) {
      t['deletedAt'] = DateTime.now()
          .subtract(const Duration(days: Library.keepDays + 1))
          .toIso8601String();
      (t['score']! as Map).remove('updatedAt');
    }
    lib = Library.shared = Library.fromJson(j)..purgeExpired();
    expect(lib.tryById(1), isNull);
    lib.recoverSetlist(l.id);
    expect(order(lib.setlistById(l.id)!), ['Hymn TBC', 2]);
  });

  test('it is erased after its days, leaving a tombstone', () {
    final l = made();
    lib.deleteSetlist(l.id);
    Library aged(int days) {
      final j = lib.toJson();
      final t = ((j['setlistTrash']! as List).single as Map)
        ..['deletedAt'] = DateTime.now()
            .subtract(Duration(days: days))
            .toIso8601String();
      (t['setlist'] as Map)
        ..remove('addedAt')
        ..remove('updatedAt');
      return Library.fromJson(j)..purgeExpired();
    }

    expect(aged(Library.keepDays - 1).isSetlistTrashed(l.id), isTrue);
    final old = aged(Library.keepDays + 1);
    expect(old.trashedSetlists, isEmpty);
    expect(old.erasedSetlists.keys, [l.uid]);
  });

  test('it follows its folder; with the folder gone it goes to the one '
      'above', () {
    lib.addSetlistFolder('', 'Gigs');
    final a = made(folder: 'Gigs › Weddings');
    lib
      ..deleteSetlist(a.id)
      ..renameSetlistFolder('Gigs', 'Shows')
      ..recoverSetlist(a.id);
    expect(lib.setlistById(a.id)!.folder, 'Shows › Weddings');

    lib
      ..deleteSetlist(a.id)
      ..deleteSetlistFolder('Shows › Weddings')
      ..recoverSetlist(a.id);
    expect(lib.setlistById(a.id)!.folder, 'Shows');

    lib
      ..deleteSetlist(a.id)
      ..deleteSetlistFolder('Shows')
      ..recoverSetlist(a.id);
    expect(lib.setlistById(a.id)!.folder, '');
  });

  test('with its library deleted it comes back in none', () {
    final band = lib.addLibrary('Band');
    final l = made();
    expect(l.library, band.uid);
    lib
      ..deleteSetlist(l.id)
      ..deleteLibrary(band.uid)
      ..recoverSetlist(l.id);
    expect(lib.setlistById(l.id)!.library, '');
  });
}
