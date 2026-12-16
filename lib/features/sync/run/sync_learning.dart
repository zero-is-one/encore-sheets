import '../engine/remember.dart';
import '../engine/snapshot_ops.dart';
import '../local/local_side.dart';
import '../model/snapshot.dart';
import '../model/sync_memory.dart';
import '../model/sync_options.dart';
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
  required SyncOptions options,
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
  if (before != null && memory.sameAs(before)) return;
  final mark = await peer.remember(memory);
  if (mark == null) return;
  await PeerMemory.save(peer.id, mark: mark, memory: memory);
}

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
