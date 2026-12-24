import '../../../core/models/score_section.dart';
import '../engine/planner_options.dart';
import '../engine/remember.dart';
import '../engine/snapshot_ops.dart';
import '../local/local_side.dart';
import '../model/snapshot.dart';
import '../model/sync_memory.dart';
import '../model/sync_plan.dart';
import 'peer_memory.dart';
import 'sync_peer.dart';

/// Remembers, here and on the other side, what both have after [plan] was
/// carried out (or, for an empty plan, after finding them the same).
/// [here] and [there] are the two sides as they were read before, and
/// [before] what was remembered then.
///
/// The scores changed here are read again from what was saved, and another
/// device says what it has: a change that didn't land isn't remembered.
Future<void> rememberSync({
  required SyncPeer peer,
  required LocalSide local,
  required PlannerOptions options,
  required SyncPlan plan,
  required Snapshot here,
  required Snapshot there,
  required SyncMemory? before,
}) async {
  if (peer.readOnly) return;
  final nowHere = plan.here.isEmpty ? here : await local.after(here, plan.here);
  final nowThere = there.copy();
  applyToSnapshot(nowThere, plan.there);
  var theirs = fingerprintsOf(nowThere, like: nowHere);
  if (!plan.there.isEmpty) {
    if (peer.applied case final said?) {
      theirs = overlaid(theirs, said, plan.there.touched);
    }
  }
  final memory = remembered(
    before: before,
    here: fingerprintsOf(nowHere),
    there: theirs,
    options: options,
    plan: plan,
  );
  // After sending, what's saved isn't [before] any more.
  if (plan.there.isEmpty && before != null && memory.sameAs(before)) return;
  final mark = await peer.remember(memory);
  // What a restore put in place meanwhile doesn't come from this sync.
  if (mark == null || !local.isCurrent) return;
  await PeerMemory.save(peer.id, mark: mark, memory: memory);
}

/// [known] without the parts [plan] changes on a side that was [there]: if
/// the sync stops before it's told that they arrived, their dates decide.
SyncMemory withoutSent(SyncMemory known, SidePlan plan, Snapshot there) {
  final scores = {...known.scores};
  final groups = {...known.groups};
  for (final op in plan.ops) {
    switch (op) {
      case PutScore(:final score):
        final parts = {...?scores[score.uid]};
        for (final MapEntry(key: section, value: v) in score.sections.entries) {
          if (section != ScoreSection.annotations) {
            parts.removeWhere(
              (name, _) =>
                  name == section.name || name.startsWith('${section.name}/'),
            );
            if (section == ScoreSection.audio) {
              parts.remove(SyncMemory.audioSettings);
            }
          } else if (parts.containsKey(SyncMemory.ink)) {
            final now =
                there.scores[score.uid]?.sections[section]?.inkKeys ?? const {};
            for (final key in {...v.inkKeys.keys, ...now.keys}) {
              if (v.inkKeys[key] != now[key]) {
                parts[SyncMemory.inkPart(key)] = null;
              }
            }
          }
        }
        if (scores.containsKey(score.uid)) scores[score.uid] = parts;
      case TrashScore(:final uid):
        scores.remove(uid);
      case ReUid(:final from, :final to):
        scores
          ..remove(from)
          ..remove(to);
      case PutGroup(:final kind, :final group):
        _forgetGroup(groups, SyncMemory.groupPart(kind, group.uid));
        if (kind == GroupKind.library) {
          _forgetGroup(groups, SyncMemory.foldersPart(group.uid));
        }
      case DeleteGroup(:final kind, :final uid):
        _forgetGroup(groups, SyncMemory.groupPart(kind, uid));
    }
  }
  return SyncMemory(scores: scores, groups: groups);
}

void _forgetGroup(Map<String, String> groups, String name) =>
    groups.removeWhere((k, _) => k == name || k.startsWith('$name/'));

/// [expected] with what a side [said] it really has: for the [touched]
/// scores (null: all of them), and every group.
SyncMemory overlaid(
  SyncMemory expected,
  SyncMemory said,
  Set<String>? touched,
) => SyncMemory(
  scores: touched == null
      ? said.scores
      : {
          for (final e in expected.scores.entries)
            if (!touched.contains(e.key)) e.key: e.value,
          for (final uid in touched) uid: ?said.scores[uid],
        },
  groups: said.groups,
);
