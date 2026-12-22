import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_rearrange.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Library.shared = Library.sample());

  test('opening a score outside the setlist closes it', () {
    final lib = Library.shared = Library.sample();
    final l = lib.setlists.first;
    lib.play(l.id, 1);
    expect(lib.setlistById(l.id)!.active, isTrue);

    lib.closeSetlist();
    expect(lib.activeSetlistId, isNull);
    expect(lib.setlists.any((s) => s.active), isFalse);
  });

  test('reordering keeps the piece being played', () {
    final lib = Library.shared = Library.sample();
    final l = lib.setlists.first;
    lib.play(l.id, 2);
    final here = l.scoreIds[1];
    lib.saveSetlist(l.rearranged([1, 0, 2]));
    expect(lib.activeSetlist!.resumeEntry!.score.id, here);
    expect(lib.lastPosition, 1);
  });

  test('adding a score twice at once adds it once', () {
    final lib = Library.shared = Library.sample();
    final l = lib.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: []),
    );
    final id = lib.scores.first.id;
    lib.addToSetlist(l.id, [id, id]);
    expect(lib.setlistById(l.id)!.scoreIds, [id]);
  });
}
