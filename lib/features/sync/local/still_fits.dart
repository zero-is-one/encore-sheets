import '../../../core/library/library.dart';
import '../../../core/models/score_section.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';

/// What [plan] replaces or deletes here, to tell whether it's still as it
/// was when the plan was made.
class PlannedOver {
  PlannedOver(this.plan, this.read) {
    for (final op in plan.ops) {
      switch (op) {
        case PutScore(:final score):
          final uid = _here(score.uid);
          final pages = score.sections.containsKey(ScoreSection.document);
          _scores[uid] = pages
              ? null
              // What it changes may be on its pages.
              : {...op.sections, ScoreSection.document};
          if (!pages || score.isItem) continue;
          // Its pieces show its pages.
          for (final s in read.scores.values) {
            if (s.parent == uid) _scores[s.uid] = null;
          }
          for (final s in Library.shared.scores) {
            if (s.parent == uid) _scores[s.uid] = null;
          }
        case TrashScore(:final uid):
          _scores[_here(uid)] = null;
        case _:
          break;
      }
    }
  }

  final SidePlan plan;

  /// This device as it was read for the plan.
  final Snapshot read;

  /// The scores by uid, and which of their parts (null: all of them).
  final _scores = <String, Set<ScoreSection>?>{};

  late final Map<String, String> _was = {
    for (final op in plan.ops)
      if (op is ReUid) op.to: op.from,
  };

  /// The uid a score still has here.
  String _here(String uid) => _was[uid] ?? uid;

  Set<String> get scores => {..._scores.keys, ..._books};

  /// The books of the pieces it changes: they show their pages.
  late final Set<String> _books = {
    for (final op in plan.ops)
      if (op is PutScore && op.score.isItem) _here(op.score.parent),
  };

  /// Whether all of it is in [now] as it was.
  bool sameIn(Snapshot now) =>
      _books.every(
        (uid) => _sameScore(read.scores[uid], now.scores[uid], const {
          ScoreSection.document,
        }),
      ) &&
      _scores.entries.every(
        (e) => _sameScore(read.scores[e.key], now.scores[e.key], e.value),
      ) &&
      plan.ops.every((op) {
        final (kind, uid) = switch (op) {
          PutGroup(:final kind, :final group) => (kind, group.uid),
          DeleteGroup(:final kind, :final uid) => (kind, uid),
          _ => (null, ''),
        };
        if (kind == null) return true;
        Map<String, SideGroup> of(Snapshot s) => switch (kind) {
          GroupKind.setlist => s.setlists,
          GroupKind.library => s.libraries,
          GroupKind.paper => s.papers,
        };
        final (a, b) = (of(read)[uid], of(now)[uid]);
        return a?.key == b?.key && a?.lastEdited == b?.lastEdited;
      });

  static bool _sameScore(
    SideScore? a,
    SideScore? b,
    Set<ScoreSection>? sections,
  ) {
    if (a == null || b == null) return a == b;
    return (sections ?? ScoreSection.values).every((s) {
      final (x, y) = (a.sections[s], b.sections[s]);
      return x?.at == y?.at && x?.key == y?.key;
    });
  }
}
