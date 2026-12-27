import '../library/library.dart';
import 'setlist.dart';
import 'setlist_note.dart';

/// The running order [now], changed by someone who saw only what of [was]
/// isn't [hidden], with what was: each after the piece it came after (the
/// nearest one still here), else first.
List<T> withHidden<T>(List<T> was, List<T> now, bool Function(T) hidden) {
  final out = [...now];
  for (var i = was.length - 1; i >= 0; i--) {
    if (!hidden(was[i])) continue;
    var after = -1;
    for (var b = i - 1; b >= 0 && after < 0; b--) {
      if (!hidden(was[b])) after = out.indexOf(was[b]);
    }
    out.insert(after + 1, was[i]);
  }
  return out;
}

/// Reordering and removing a setlist's scores by slot (index into
/// [Setlist.scoreIds]), so a repeated score is still one entry.
extension SetlistRearrange on Setlist {
  /// This setlist with its scores in a new order: [slots] lists current
  /// slots in their new order, and slots left out are removed. Empty slots
  /// ([placeholders], [waiting]) keep their place in the running order,
  /// moving up past removed scores, and notes follow their pieces. Doesn't
  /// save.
  Setlist rearranged(List<int> slots) {
    // Where each slot sits in the running order (empty slots included).
    final at = <int>[
      for (final (i, e) in runningOrder.indexed)
        if (e.scoreId != null) i,
    ];
    final kept = slots.toSet();
    final gone = [
      for (var s = 0; s < scoreIds.length; s++)
        if (!kept.contains(s) && s < at.length) at[s],
    ];
    int shift(int i) => i - gone.where((g) => g < i).length;
    return copyWith(
      scoreIds: [for (final s in slots) scoreIds[s]],
      stickies: notesAfter(slots),
      placeholders: [
        for (final p in placeholders) (index: shift(p.index), note: p.note),
      ],
      waiting: {for (final e in waiting.entries) shift(e.key): e.value},
    );
  }

  /// This setlist for someone else, without its scores in the Trash.
  Setlist get withoutTrashed => scoreIds.any(Library.shared.isTrashed)
      ? rearranged([
          for (final (slot, id) in scoreIds.indexed)
            if (!Library.shared.isTrashed(id)) slot,
        ])
      : this;

  /// [ids] as its new running order, with its scores that are in the Trash
  /// where they were among the others.
  List<int> keepingTrashed(List<int> ids) =>
      withHidden(scoreIds, ids, Library.shared.isTrashed);

  /// The slot holding [scoreId] closest to [near] (-1 if it isn't in it):
  /// where a piece is after the order changed.
  int slotNear(int scoreId, int near) {
    var best = -1;
    for (final (i, id) in scoreIds.indexed) {
      if (id != scoreId) continue;
      if (best < 0 || (i - near).abs() < (best - near).abs()) best = i;
    }
    return best;
  }

  /// Where the piece at [slot] of [was], this setlist before a change, is
  /// now (-1 if it was taken out). A repeated score is told apart by which
  /// time it comes, unless there are more or fewer of it now.
  int slotFrom(Setlist was, int slot) {
    if (slot < 0 || slot >= was.scoreIds.length) return -1;
    final id = was.scoreIds[slot];
    List<int> slotsIn(Setlist l) => [
      for (final (i, x) in l.scoreIds.indexed)
        if (x == id) i,
    ];
    final (before, now) = (slotsIn(was), slotsIn(this));
    return before.length == now.length
        ? now[before.indexOf(slot)]
        : slotNear(id, slot);
  }

  /// The slot right after the piece that came before [slot] in [was], this
  /// setlist before a change (the nearest one still here; 0 if none is).
  int slotAfter(Setlist was, int slot) {
    for (var s = slot.clamp(0, was.scoreIds.length) - 1; s >= 0; s--) {
      final at = slotNear(was.scoreIds[s], s);
      if (at >= 0) return at + 1;
    }
    return 0;
  }

  /// Whether [other] has the same running order (scores and empty slots).
  bool sameOrderAs(Setlist other) {
    if (scoreIds.length != other.scoreIds.length ||
        placeholders.length != other.placeholders.length) {
      return false;
    }
    for (var i = 0; i < scoreIds.length; i++) {
      if (scoreIds[i] != other.scoreIds[i]) return false;
    }
    for (var i = 0; i < placeholders.length; i++) {
      if (placeholders[i].index != other.placeholders[i].index) return false;
    }
    return true;
  }
}
