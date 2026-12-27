import '../library/library.dart';
import 'setlist.dart';

/// A piece's place in a setlist, for its notes: the score, by its permanent
/// uid (a piece keeps its notes wherever it's moved to, and on every device),
/// and which time it comes in the running order (0: the first).
typedef SetlistPlace = ({String score, int nth});

/// A sticky note that belongs to a setlist: to one piece in it ([place]) or
/// to all of it (null). The setlist's program notes ([Setlist.notes]) are
/// the oldest one about all of it, and not among these.
class SetlistNote {
  const SetlistNote({
    required this.id,
    required this.text,
    this.color,
    this.place,
  });

  factory SetlistNote.fromJson(Map<String, Object?> j) => SetlistNote(
    id: j['id'] as int? ?? 0,
    text: j['text'] as String? ?? '',
    color: j['color'] as int?,
    place: switch (j['score']) {
      final String score => (score: score, nth: j['nth'] as int? ?? 0),
      _ => null,
    },
  );

  /// The [id] the program notes go by in [SetlistPlaces.allNotes].
  static const program = 0;

  /// When it was made (µs since 1970), unique in its setlist: the newest
  /// come first.
  final int id;
  final String text;

  /// Its paper (ARGB); null for yellow.
  final int? color;
  final SetlistPlace? place;

  SetlistNote at(SetlistPlace? place) =>
      SetlistNote(id: id, text: text, color: color, place: place);

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'color': ?color,
    if (place case final p?) ...{'score': p.score, if (p.nth > 0) 'nth': p.nth},
  };

  static List<SetlistNote> listFromJson(Object? json) => [
    for (final n in (json as List?) ?? const [])
      SetlistNote.fromJson((n as Map).cast()),
  ];

  @override
  bool operator ==(Object other) =>
      other is SetlistNote &&
      other.id == id &&
      other.text == text &&
      other.color == color &&
      other.place == place;

  @override
  int get hashCode => Object.hash(id, text, color, place);
}

/// Which notes go with which piece.
extension SetlistPlaces on Setlist {
  /// What score [id] goes by in [SetlistPlace]; null for one that's gone.
  static String? keyOf(int id) => switch (Library.shared.tryById(id)) {
    null => null,
    // Only the sample library has scores without a uid.
    final s when s.uid.isEmpty => '#$id',
    final s => s.uid,
  };

  /// The place of the piece at [slot] (index into [scoreIds]).
  SetlistPlace? placeAt(int slot) {
    if (slot < 0 || slot >= scoreIds.length) return null;
    final id = scoreIds[slot];
    final score = keyOf(id);
    if (score == null) return null;
    return (
      score: score,
      nth: scoreIds.take(slot).where((x) => x == id).length,
    );
  }

  /// The slot of the piece at [place]; -1 if it isn't in it.
  int slotOfPlace(SetlistPlace place) {
    var left = place.nth;
    for (final (slot, id) in scoreIds.indexed) {
      if (keyOf(id) == place.score && left-- == 0) return slot;
    }
    return -1;
  }

  /// This setlist without the notes of pieces that aren't in it any more.
  Setlist withoutLostNotes() {
    if (stickies.every((n) => n.place == null)) return this;
    final count = <String, int>{};
    for (final score in [...scoreIds.map(keyOf).nonNulls, ...waiting.values]) {
      count[score] = (count[score] ?? 0) + 1;
    }
    bool here(SetlistPlace? p) => p == null || p.nth < (count[p.score] ?? 0);
    final kept = [
      for (final n in stickies)
        if (here(n.place)) n,
    ];
    return kept.length == stickies.length ? this : copyWith(stickies: kept);
  }

  /// The notes, once the pieces at [slots] are the running order
  /// (`rearranged`): each follows its piece, also when a score comes more
  /// than once. Those of pieces left out go.
  List<SetlistNote> notesAfter(List<int> slots) {
    if (stickies.every((n) => n.place == null)) return stickies;
    final now = <SetlistPlace, SetlistPlace>{};
    final come = <String, int>{};
    for (final s in slots) {
      if (placeAt(s) case final was?) {
        final nth = come[was.score] ?? 0;
        come[was.score] = nth + 1;
        now[was] = (score: was.score, nth: nth);
      }
    }
    final here = {for (var s = 0; s < scoreIds.length; s++) ?placeAt(s)};
    return [
      for (final n in stickies)
        if (!here.contains(n.place))
          n
        else if (now[n.place] case final to?)
          n.at(to),
    ];
  }

  /// Every note, the newest first: the program notes, as note
  /// [SetlistNote.program], come last.
  List<SetlistNote> get allNotes => [
    ...[...stickies]..sort((a, b) => b.id.compareTo(a.id)),
    if (notes.isNotEmpty)
      SetlistNote(id: SetlistNote.program, text: notes, color: notesColor),
  ];

  /// This setlist with [all] ([allNotes], changed) as its notes.
  Setlist withNotes(List<SetlistNote> all) {
    final program = all
        .where((n) => n.id == SetlistNote.program && n.place == null)
        .firstOrNull;
    return copyWith(
      notes: program?.text ?? '',
      notesColor: () => program?.color,
      stickies: [
        for (final n in all)
          if (n != program) n,
      ],
    );
  }
}

extension SetlistNoteChanges on Setlist {
  /// This setlist with what changed in its notes from [was] to [now]; what
  /// else changed in it meanwhile stays. A note changed there and deleted
  /// here is kept.
  Setlist withNoteChanges(List<SetlistNote> was, List<SetlistNote> now) {
    final before = {for (final n in was) n.id: n};
    final after = {for (final n in now) n.id: n};
    final all = {for (final n in allNotes) n.id: n};
    for (final id in {...before.keys, ...after.keys}) {
      final (old, next, here) = (before[id], after[id], all[id]);
      if (old == next) continue;
      if (next == null) {
        all.remove(id);
      } else if (old == null || here == null) {
        // Two devices can each have written the first program notes.
        final free = here == null || here == next
            ? id
            : DateTime.now().microsecondsSinceEpoch;
        all[free] = SetlistNote(
          id: free,
          text: next.text,
          color: next.color,
          place: next.place,
        );
      } else {
        all[id] = SetlistNote(
          id: id,
          text: next.text != old.text ? next.text : here.text,
          color: next.color != old.color ? next.color : here.color,
          place: next.place != old.place ? next.place : here.place,
        );
      }
    }
    return withNotes([...all.values]);
  }
}
