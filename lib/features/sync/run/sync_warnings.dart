import '../model/snapshot.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import 'sync_peer.dart';

/// Something the user confirms before a sync goes on.
enum SyncWarningKind {
  /// The side being updated has scores; the source has none.
  emptySource,

  /// Many scores would be deleted on one side.
  massDelete,

  /// Markings made on a side since the last sync would be replaced.
  replacedInk,

  /// The two clocks disagree, and something is settled by them.
  clockSkew,

  /// The cloud folder has no library yet: upload this one?
  newFolder,

  /// The options saved by an older version did less ([SyncOptions.doesMore]).
  doesMore,
}

class SyncWarning {
  const SyncWarning(
    this.kind, {
    this.side,
    this.count = 0,
    this.offset,
    this.trash = true,
  });

  final SyncWarningKind kind;
  final SyncSide? side;
  final int count;
  final Duration? offset;

  /// Scores deleted on [side] go to its Trash (a cloud folder has none).
  final bool trash;
}

/// How far apart two clocks may be before it's worth a warning.
const _clockTolerance = Duration(minutes: 2);

/// Whether deleting [trashed] of [scores] scores is worth asking about:
/// more than 10, or more than a quarter of the library (but never for one
/// or two scores).
bool isMassDelete(int trashed, int scores) =>
    trashed > 10 || (trashed >= 3 && trashed > scores / 4);

/// What to confirm before carrying out [plan], in order, each once.
List<SyncWarning> warningsFor(
  SyncPlan plan, {
  required SyncPeer peer,
  required SyncOptions options,
  required Snapshot here,
  required Snapshot there,
}) {
  final out = <SyncWarning>[
    if (options.doesMore) const SyncWarning(SyncWarningKind.doesMore),
    if (peer.isNew && options.direction != SyncDirection.toThis)
      const SyncWarning(SyncWarningKind.newFolder),
  ];
  final offset = peer.clockOffset;
  if (offset != null &&
      offset.abs() > _clockTolerance &&
      !options.mirrors &&
      plan.byClock.isNotEmpty) {
    out.add(SyncWarning(SyncWarningKind.clockSkew, offset: offset));
  }
  for (final (side, target, source) in [
    (SyncSide.here, here, there),
    if (!peer.readOnly) (SyncSide.there, there, here),
  ]) {
    final trash = side == SyncSide.here || peer.hasTrash;
    final trashed = plan.of(side).ops.whereType<TrashScore>().length;
    if (options.direction != SyncDirection.twoWay &&
        !target.isEmpty &&
        source.isEmpty &&
        !plan.of(side).isEmpty) {
      out.add(
        SyncWarning(SyncWarningKind.emptySource, side: side, trash: trash),
      );
    } else if (isMassDelete(trashed, target.scores.length)) {
      out.add(
        SyncWarning(
          SyncWarningKind.massDelete,
          side: side,
          count: trashed,
          trash: trash,
        ),
      );
    }
    final replaced = plan.replacedInk[side]!.length;
    if (replaced > 0) {
      out.add(
        SyncWarning(SyncWarningKind.replacedInk, side: side, count: replaced),
      );
    }
  }
  return out;
}
