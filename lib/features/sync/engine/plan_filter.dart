import '../../../core/models/score_section.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import 'category_uids.dart';
import 'hold_pages.dart';
import 'keep_categories.dart';
import 'keep_libraries.dart';
import 'planner.dart' show sharedLayerIdsIn, stampIdsIn;

/// A change the user left out: what [side] would get in [lane] for the
/// score, setlist, library or paper [uid].
typedef LeftOut = ({SyncSide side, Lane lane, String uid});

/// [plan] without the changes in [out]. A score left out of "New scores"
/// takes the items made from it along; files, stamps and layers nothing
/// uses any more are dropped. A score whose new pages are left out keeps
/// what was made on its own ([holdPages]), and one whose markings are left
/// out keeps the pages they're on. A book stays when one of its pieces does.
SyncPlan withoutLeftOut(SyncPlan plan, Set<LeftOut> out) {
  if (out.isEmpty) return plan;
  final result = SyncPlan(thereIsFolder: plan.thereIsFolder)
    ..unanswered = plan.unanswered;
  bool left(SyncSide side, Lane lane, String uid) =>
      out.contains((side: side, lane: lane, uid: uid));
  for (final side in SyncSide.values) {
    final from = plan.of(side);
    final to = result.of(side)
      ..audio = from.audio
      ..oldTurns.addAll(from.oldTurns);
    final droppedNew = <String>{};
    final books = {
      for (final op in from.ops)
        if (op is TrashScore && left(side, Lane.trash, op.uid)) op.parent,
    };
    for (final op in from.ops) {
      if (op is PutScore &&
          op.isNew &&
          left(side, Lane.newScores, op.score.uid)) {
        droppedNew.add(op.score.uid);
      }
    }
    for (final op in from.ops) {
      switch (op) {
        case PutScore(isNew: true, :final score):
          if (droppedNew.contains(score.uid) ||
              droppedNew.contains(score.parent)) {
            continue;
          }
          to.ops.add(op);
        case PutScore(:final score):
          if (score.sections.containsKey(ScoreSection.audio) &&
              left(side, Lane.audio, score.uid)) {
            to.oldTurns.add(score.uid);
          }
          final parts = {
            for (final e in score.sections.entries)
              if (!left(side, laneOf(e.key), score.uid)) e.key: e.value,
          };
          if (parts.isEmpty) continue;
          to.ops.add(
            parts.length == score.sections.length
                ? op
                : PutScore(score.copyWith(sections: parts), isNew: false),
          );
        case TrashScore(:final uid):
          if (!left(side, Lane.trash, uid) && !books.contains(uid)) {
            to.ops.add(op);
          }
        case PutGroup(group: SideGroup(:final uid)) || DeleteGroup(:final uid):
          if (!left(side, Lane.groups, uid)) to.ops.add(op);
        case ReUid():
          to.ops.add(op);
      }
    }
  }
  for (final MapEntry(key: uid, value: pages) in plan.otherPages.entries) {
    final to = pages.to;
    if (to == null) continue;
    // Left out itself, or something on the old pages that has to move along
    // or go.
    final theirs = pages.had[to.other]!;
    if (!left(to, Lane.details, uid) &&
        !leavesPieces(uid, result.of(to).ops, pages.had[to]!, theirs) &&
        !pages.had[to]!.values.any(
          (s) =>
              left(to, Lane.annotations, s.uid) &&
                  marksWouldMove(s, theirs[s.uid], ink: true) ||
              left(to, Lane.details, s.uid) &&
                  (_showsOthers(s, theirs[s.uid]) ||
                      marksWouldMove(s, theirs[s.uid], ink: false)),
        )) {
      continue;
    }
    // On the pages that stay, they aren't gone.
    result
        .of(to)
        .ops
        .removeWhere((o) => o is TrashScore && pages.lost.contains(o.uid));
    for (final side in SyncSide.values) {
      holdPages(uid, result.of(side).ops, pages.had[side]!);
    }
  }
  // Its scores go by the categories a side's library has then.
  for (final side in SyncSide.values) {
    result.categoryUids[side]!.addAll(plan.categoryUids[side]!);
    result.renamedValues[side]!.addAll(plan.renamedValues[side]!);
    undoCategoryUids(
      result,
      side,
      (library) => left(side, Lane.groups, library),
    );
  }
  keepCategoryUids(result);
  result.clearedParts.addAll(plan.clearedParts);
  result.clearedPlaces.addAll(plan.clearedPlaces);
  result.lentLibraries.addAll(plan.lentLibraries);
  result.shelves.addAll(plan.shelves);
  result.sharedCategories.addAll(plan.sharedCategories);
  keepLibraries(result);
  keepCategoryValues(result);
  keepValuesUsed(result);
  for (final side in SyncSide.values) {
    final from = plan.of(side);
    final to = result.of(side);
    final used = <String>{};
    final stamps = <String>{};
    final layers = <String>{};
    for (final op in to.ops) {
      if (op case PutGroup(kind: GroupKind.paper, :final group)) {
        used.addAll([?group.pdf?.hash]);
      }
      if (op is! PutScore) continue;
      used.addAll([?op.score.pdf?.hash, ?op.score.audio?.hash]);
      final ink = op.score.sections[ScoreSection.annotations]?.data;
      stamps.addAll(stampIdsIn(ink));
      layers.addAll(sharedLayerIdsIn(ink));
    }
    to.files.addAll({
      for (final e in from.files.entries)
        if (used.contains(e.key)) e.key: e.value,
    });
    to.stamps.addAll({
      for (final e in from.stamps.entries)
        if (stamps.contains(e.key)) e.key: e.value,
    });
    to.layers.addAll({
      for (final e in from.layers.entries)
        if (layers.contains(e.key)) e.key: e.value,
    });
  }
  for (final side in SyncSide.values) {
    final marked = {
      for (final o in result.of(side).ops)
        if (o is PutScore &&
            o.score.sections.containsKey(ScoreSection.annotations))
          o.score.uid,
    };
    result.keptInk.addAll(plan.keptInk.intersection(marked));
    result.replacedInk[side]!.addAll(
      plan.replacedInk[side]!.intersection(marked),
    );
  }
  result.byClock.addAll(
    plan.byClock.where(
      (c) => !SyncSide.values.any((s) => left(s, c.lane, c.uid)),
    ),
  );
  for (final e in plan.log) {
    final lane = _laneOf(e);
    final side = e.side;
    if (lane != null &&
        side != null &&
        e.uid.isNotEmpty &&
        left(side, lane, e.uid)) {
      continue;
    }
    if (e.kind == SyncEventKind.trashing &&
        side != null &&
        !result.of(side).ops.any((o) => o is TrashScore && o.uid == e.uid)) {
      result.log.add(
        SyncEvent(SyncEventKind.keptParent, name: e.name, side: side),
      );
      continue;
    }
    result.log.add(e);
  }
  dropUndone(result);
  return result;
}

/// Whether a piece is on other pages of its book in [theirs] than in [mine].
bool _showsOthers(SideScore mine, SideScore? theirs) =>
    theirs != null &&
    mine.isItem &&
    mine.sections[ScoreSection.document]?.key !=
        theirs.sections[ScoreSection.document]?.key;

Lane? _laneOf(SyncEvent e) => switch (e.kind) {
  SyncEventKind.adding => Lane.newScores,
  SyncEventKind.updating => e.lane,
  SyncEventKind.trashing => Lane.trash,
  SyncEventKind.addingGroup ||
  SyncEventKind.updatingGroup ||
  SyncEventKind.deletingGroup => Lane.groups,
  _ => null,
};
