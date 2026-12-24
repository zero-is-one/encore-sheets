import '../../../core/models/score_section.dart';
import '../model/details_view.dart';
import '../model/pieces.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';
import 'hold_pages.dart' show dropUndone;

/// The categories [side] has once [plan] is carried out.
Set<Object?> _categoriesAfter(SyncPlan plan, SyncSide side) {
  final libraries = {...plan.shelves[side]!.libraries};
  for (final o in plan.of(side).ops) {
    if (o case PutGroup(kind: GroupKind.library, :final group)) {
      libraries[group.uid] = group;
    } else if (o case DeleteGroup(kind: GroupKind.library, :final uid)) {
      libraries.remove(uid);
    }
  }
  return {
    for (final l in libraries.values)
      for (final c in categoriesIn(l.data)) c['uid'],
  };
}

/// Leaves the scores [plan] changes their values in a category that was only
/// deleted on the other side and stays here (libraries aren't synced, or
/// that change was left out): deleting it is what cleared them there. They
/// go with the category, or it comes back with them.
void keepCategoryValues(SyncPlan plan) {
  if (plan.sharedCategories.isEmpty) return;
  const section = ScoreSection.details;
  final after = {for (final s in SyncSide.values) s: _categoriesAfter(plan, s)};
  var dropped = false;
  for (final side in SyncSide.values) {
    final waiting = plan.sharedCategories
        .intersection(after[side]!)
        .difference(after[side.other]!);
    if (waiting.isEmpty) continue;
    final ops = plan.of(side).ops;
    for (final (i, op) in ops.indexed.toList().reversed) {
      if (op is! PutScore || op.isNew) continue;
      final v = op.score.sections[section];
      final own = plan.shelves[side]!.details[op.score.uid];
      if (v == null || own == null) continue;
      final now = categoryValuesIn(v.data);
      final kept = {
        for (final e in categoryValuesIn(own.data).entries)
          if (waiting.contains(e.key) && !now.containsKey(e.key))
            e.key: e.value,
      };
      if (kept.isEmpty) continue;
      final all = SectionValue(
        at: v.at,
        data: {
          ...?(v.data as Map?)?.cast<String, Object?>(),
          'categories': {...now, ...kept},
        },
        by: v.by,
      );
      final parts = {...op.score.sections, section: all};
      if (all.key == own.key) parts.remove(section);
      if (parts.isEmpty) {
        ops.removeAt(i);
      } else {
        ops[i] = PutScore(op.score.copyWith(sections: parts), isNew: false);
      }
      dropped = true;
    }
  }
  if (dropped) dropUndone(plan);
}
