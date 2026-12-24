import '../../../core/models/score_section.dart';
import '../../../core/values/value_match.dart' show foldValue;
import '../model/details_view.dart';
import '../model/pieces.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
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

/// The values the scores of [side] have in each category once [plan] is
/// carried out ([foldValue]).
Map<String, Set<String>> _valuesAfter(SyncPlan plan, SyncSide side) {
  const section = ScoreSection.details;
  final details = {...plan.shelves[side]!.details};
  for (final o in plan.of(side).ops) {
    if (o case PutScore(:final score)) {
      if (score.sections[section] case final v?) details[score.uid] = v;
    } else if (o is TrashScore) {
      details.remove(o.uid);
    }
  }
  final used = <String, Set<String>>{};
  for (final v in details.values) {
    for (final e in categoryValuesIn(v.data).entries) {
      (used[e.key] ??= {}).addAll([
        for (final x in e.value! as List) foldValue('$x'),
      ]);
    }
  }
  return used;
}

/// Keeps the values in the categories [plan] changes that scores there have
/// once it's carried out: what takes them off those may not come along.
void keepValuesUsed(SyncPlan plan) {
  for (final side in SyncSide.values) {
    final ops = plan.of(side).ops;
    final libraries = plan.shelves[side]!.libraries;
    late final used = _valuesAfter(plan, side);
    for (final (i, op) in ops.indexed.toList().reversed) {
      if (op is! PutGroup || op.kind != GroupKind.library) continue;
      final own = libraries[op.group.uid];
      if (own == null) continue;
      final had = {for (final c in categoriesIn(own.data)) c['uid']: c};
      var kept = false;
      final categories = <Map<String, Object?>>[];
      for (final c in categoriesIn(op.group.data)) {
        final values = valuesOf(c);
        final now = {for (final v in values) foldValue(v)};
        final gone = [
          for (final v in valuesOf(had[c['uid']] ?? const {}))
            if (!now.contains(foldValue(v)) &&
                (used[c['uid']]?.contains(foldValue(v)) ?? false))
              v,
        ];
        kept = kept || gone.isNotEmpty;
        categories.add(
          gone.isEmpty
              ? c
              : {
                  ...c,
                  'values': [...values, ...gone],
                },
        );
      }
      if (!kept) continue;
      final g = SideGroup(
        uid: op.group.uid,
        name: op.group.name,
        at: op.group.at,
        data: {...op.group.data, 'categories': categories},
      );
      if (g.key != own.key) {
        ops[i] = PutGroup(op.kind, g, isNew: op.isNew);
        continue;
      }
      ops.removeAt(i);
      plan.log.removeWhere(
        (e) =>
            e.kind == SyncEventKind.updatingGroup &&
            e.side == side &&
            e.uid == g.uid,
      );
    }
  }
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
