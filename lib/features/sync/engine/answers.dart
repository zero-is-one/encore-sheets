import '../model/snapshot.dart';
import '../model/sync_plan.dart';
import 'merge_asker.dart';

/// Answers to "Ask me" questions given before the sync runs: for one
/// difference ([byKey], by [MergeQuestion.key]) or for a whole lane
/// ([byLane]). A null pick means skip (leave both as they are).
class MergeAnswers {
  final Map<String, SyncSide?> byKey = {};
  final Map<Lane, SyncSide?> byLane = {};

  bool get isEmpty => byKey.isEmpty && byLane.isEmpty;

  /// The answer for [q], if one was given: its own, else its lane's.
  ({bool found, SyncSide? pick}) of(MergeQuestion q) {
    if (byKey.containsKey(q.key)) return (found: true, pick: byKey[q.key]);
    if (byLane.containsKey(q.lane)) return (found: true, pick: byLane[q.lane]);
    return (found: false, pick: null);
  }

  void clear() {
    byKey.clear();
    byLane.clear();
  }
}

/// For a preview: answers what was answered, and collects the rest
/// ([pending]) without asking anyone.
class PreviewAsker implements MergeAsker {
  PreviewAsker(this.answers);

  final MergeAnswers answers;

  /// Questions no answer covers yet, in order.
  final List<MergeQuestion> pending = [];

  /// "Which score is this?" questions left open.
  int unmatched = 0;

  @override
  Future<MergeAnswer> ask(MergeQuestion q) async {
    final a = answers.of(q);
    if (!a.found) pending.add(q);
    return (pick: a.pick, forAll: false);
  }

  @override
  Future<String?> whichScore(
    SideScore score,
    SyncSide side,
    List<SideScore> candidates,
  ) async {
    unmatched++;
    return null;
  }
}

/// For a run: answers what was answered, and asks [fallback] the rest.
class AnsweringAsker implements MergeAsker {
  AnsweringAsker(this.answers, this.fallback);

  final MergeAnswers answers;
  final MergeAsker fallback;

  @override
  Future<MergeAnswer> ask(MergeQuestion q) async {
    final a = answers.of(q);
    if (a.found) return (pick: a.pick, forAll: false);
    return fallback.ask(q);
  }

  @override
  Future<String?> whichScore(
    SideScore score,
    SyncSide side,
    List<SideScore> candidates,
  ) => fallback.whichScore(score, side, candidates);
}
