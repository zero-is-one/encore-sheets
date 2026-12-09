import 'setlist.dart';

/// Reordering and removing a setlist's scores by slot (index into
/// [Setlist.scoreIds]), so a repeated score is still one entry.
extension SetlistRearrange on Setlist {
  /// This setlist with its scores in a new order: [slots] lists current
  /// slots in their new order, and slots left out are removed. Empty slots
  /// ([placeholders], [waiting]) keep their place in the running order,
  /// moving up past removed scores. Doesn't save.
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
      placeholders: [
        for (final p in placeholders) (index: shift(p.index), note: p.note),
      ],
      waiting: {for (final e in waiting.entries) shift(e.key): e.value},
    );
  }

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
