import '../../../core/models/score_section.dart';
import '../../../core/values/value_match.dart' show foldValue;
import '../model/details_view.dart';
import '../model/pieces.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';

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
