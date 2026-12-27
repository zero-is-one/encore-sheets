import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_note.dart';
import 'package:encore_sheets/core/models/setlist_rearrange.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Library lib;
  late Setlist list;

  setUp(() {
    lib = Library.shared = Library.sample();
    // Score 1 comes twice.
    list = lib.saveSetlist(
      const Setlist(
        id: 'gig',
        name: 'Gig',
        meta: '',
        scoreIds: [1, 7, 1, 8],
        notes: 'Doors at 7',
      ),
    );
    list = lib.saveSetlist(
      list.copyWith(
        stickies: [
          for (final (slot, text) in [(0, 'one'), (2, 'three'), (3, 'four')])
            SetlistNote(id: slot + 1, text: text, place: list.placeAt(slot)),
          const SetlistNote(id: 9, text: 'Black shirts'),
        ],
      ),
    );
  });

  /// The note texts by slot, those about all of it under -1.
  Map<int, List<String>> notesOf(Setlist l) {
    final out = <int, List<String>>{};
    for (final n in l.allNotes) {
      final slot = n.place == null ? -1 : l.slotOfPlace(n.place!);
      (out[slot] ??= []).add(n.text);
    }
    return out;
  }

  test('notes are the same read back', () {
    final back = Setlist.fromJson(list.toJson());
    expect(back.stickies, list.stickies);
    expect(notesOf(back), {
      -1: ['Black shirts', 'Doors at 7'],
      0: ['one'],
      2: ['three'],
      3: ['four'],
    });
  });

  test('notes follow their pieces, a repeated one too', () {
    final moved = list.rearranged([3, 2, 0, 1]);
    expect(moved.scoreIds, [8, 1, 1, 7]);
    expect(notesOf(moved), {
      -1: ['Black shirts', 'Doors at 7'],
      0: ['four'],
      1: ['three'],
      2: ['one'],
    });
    // The first of the two goes: the second keeps its own.
    final fewer = lib.saveSetlist(list.rearranged([1, 2, 3]));
    expect(notesOf(fewer), {
      -1: ['Black shirts', 'Doors at 7'],
      1: ['three'],
      2: ['four'],
    });
  });

  test('a piece taken out loses its notes, one in the Trash keeps them', () {
    lib.trashScores([8]);
    expect(notesOf(lib.saveSetlist(list))[3], ['four']);
    final without = lib.saveSetlist(list.copyWith(scoreIds: [1, 7, 1]));
    expect(without.stickies.map((n) => n.text), isNot(contains('four')));
    // Undo.
    expect(notesOf(lib.saveSetlist(list))[3], ['four']);
  });

  test('the editor moves, takes out and puts back notes with a piece', () {
    final m = SetlistEditorModel(setlist: list);
    addTearDown(m.dispose);
    expect(notesOf(m.toSetlist()), notesOf(list));
    m.reorder(2, 0);
    expect(m.entries.first.notes.single.text, 'three');
    expect(notesOf(m.toSetlist())[0], ['three']);
    expect(notesOf(m.toSetlist())[1], ['one']);
    // The same score again, ahead of the others: it has none.
    m.add(1, index: 0);
    expect(notesOf(m.toSetlist())[0], isNull);
    expect(notesOf(m.toSetlist())[1], ['three']);
    final undo = m.remove(m.entries[1].key);
    expect(notesOf(m.toSetlist()).values, isNot(contains(['three'])));
    undo();
    expect(notesOf(m.toSetlist())[1], ['three']);
  });

  test('changes are put in what the setlist has by then', () {
    final was = list.allNotes;
    final now = [
      for (final n in was)
        if (n.id == 1)
          SetlistNote(id: 1, text: 'one, louder', place: n.place)
        else if (n.id != 9)
          n,
      const SetlistNote(id: 20, text: 'New'),
    ];
    final here = list.copyWith(
      notes: 'Doors at 8',
      stickies: [
        for (final n in list.stickies)
          if (n.id != 1) n,
      ],
    );
    final merged = here.withNoteChanges(was, now);
    expect(merged.notes, 'Doors at 8');
    expect(
      merged.stickies.map((n) => n.text),
      unorderedEquals([
        // Deleted here, but changed there.
        'one, louder',
        'three',
        'four',
        'New',
      ]),
    );
    // Again, it changes nothing.
    expect(merged.withNoteChanges(was, now).allNotes, merged.allNotes);
  });
}
