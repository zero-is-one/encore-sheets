import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_note.dart';
import 'package:encore_sheets/core/models/setlist_rearrange.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Scores in the Trash show in no setlist, but keep their places in it.
void main() {
  late Library lib;
  late Setlist list;

  setUp(() {
    lib = Library.shared = Library.sample();
    list = lib.setlistById('grade3')!;
    expect(list.scoreIds, [1, 7, 8, 9]);
    lib.trashScores([7]);
  });

  List<int> shown(Setlist l) => [for (final s in l.scores) s.id];
  List<int> stored() => lib.setlistById('grade3')!.scoreIds;

  SetlistEditorModel edit() {
    final m = SetlistEditorModel(setlist: lib.setlistById('grade3'));
    addTearDown(m.dispose);
    return m;
  }

  List<int?> rows(SetlistEditorModel m) => [
    for (final e in m.entries) e.scoreId,
  ];
  int keyOf(SetlistEditorModel m, int id) =>
      m.entries.firstWhere((e) => e.scoreId == id).key;

  test('it is left out of the scores, count, places and play order', () {
    expect(shown(list), [1, 8, 9]);
    expect(list.count, 3);
    expect(list.placeOf(2), (number: 2, of: 3));
    expect(list.placeOf(3), (number: 3, of: 3));
    // Read as it was deleted.
    expect(list.placeOf(1), (number: 2, of: 4));
    expect(list.placeOf(-1), (number: 0, of: 3));
    expect(list.entryFrom(1)!.score.id, 8);
    expect(list.withoutTrashed.scoreIds, [1, 8, 9]);

    lib.recover(7);
    expect(shown(list), [1, 7, 8, 9]);
    expect(list.count, 4);
    expect(list.withoutTrashed, same(list));
  });

  test('changes made without seeing it keep it after the same piece', () {
    lib.addToSetlist('grade3', [2]);
    expect(stored(), [1, 7, 8, 9, 2]);
    lib.removeFromSetlist('grade3', 8);
    expect(stored(), [1, 7, 9, 2]);
    final now = lib.setlistById('grade3')!;
    expect(now.keepingTrashed([2, 9, 1]), [2, 9, 1, 7]);
    // Without that piece, after the one before; without any, first.
    expect(list.keepingTrashed([9, 8]), [7, 9, 8]);
    lib.trashScores([8]);
    expect(list.keepingTrashed([9, 1, 2]), [9, 1, 7, 8, 2]);
  });

  test('the editor has no row for it, and keeps it', () {
    final m = edit();
    expect(rows(m), [1, 8, 9]);
    expect(m.pieces, 3);
    expect(m.contains(7), isFalse);
    expect(m.toSetlist().scoreIds, [1, 7, 8, 9]);
    m.add(2, index: 0);
    m.reorder(3, 1);
    expect(rows(m), [2, 9, 1, 8]);
    expect(m.toSetlist().scoreIds, [2, 9, 1, 7, 8]);
    final undo = m.remove(keyOf(m, 1));
    expect(m.toSetlist().scoreIds, [7, 2, 9, 8]);
    undo();
    expect(m.toSetlist().scoreIds, [2, 9, 1, 7, 8]);
  });

  test('with its notes, and beside the empty slots', () {
    lib.recover(7);
    lib.saveSetlist(
      list.copyWith(
        placeholders: [(index: 1, note: 'Hymn')],
        stickies: [SetlistNote(id: 5, text: 'slow', place: list.placeAt(1))],
      ),
    );
    lib.trashScores([7]);
    final m = edit();
    expect(rows(m), [1, null, 8, 9]);
    m.reorder(3, 0);
    final saved = lib.saveSetlist(m.toSetlist());
    expect([for (final e in saved.runningOrder) e.scoreId], [9, 1, null, 7, 8]);
    expect(saved.stickies.single.text, 'slow');
    expect(saved.stickies.single.place, saved.placeAt(2));
  });

  test('deleted, recovered or erased while the editor is open', () {
    final m = edit()
      ..select(null)
      ..reorder(2, 0);
    expect(rows(m), [9, 1, 8]);
    lib.trashScores([1]);
    expect(rows(m), [9, 8]);
    expect(m.toSetlist().scoreIds, [9, 1, 7, 8]);
    lib.recover(7);
    expect(rows(m), [9, 7, 8]);
    lib.eraseFromTrash(1);
    expect(m.toSetlist().scoreIds, [9, 7, 8]);
  });
}
