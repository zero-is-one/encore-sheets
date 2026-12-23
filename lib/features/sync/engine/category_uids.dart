import '../../../core/models/score_section.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';

/// Details [v] with the values in category [from] under uid [to]; [v]
/// itself when there are none.
SectionValue? withCategoryUid(SectionValue? v, String from, String to) {
  final data = v?.data;
  if (v == null || data is! Map) return v;
  final had = data['categories'];
  if (had is! Map || !had.containsKey(from)) return v;
  return SectionValue(
    at: v.at,
    data: {
      ...data,
      'categories': {
        for (final e in had.entries)
          if (e.key != from) e.key: e.value,
        to: had[from],
      },
    },
    by: v.by,
  );
}

/// Adds to [plan] what gives each side's scores the uids its categories
/// take ([SyncPlan.categoryUids]), for those whose details don't change
/// otherwise.
void keepCategoryUids(SyncPlan plan) {
  for (final side in SyncSide.values) {
    final ops = plan.of(side).ops;
    for (final s in plan.renamedValues[side]!.values) {
      if (ops.any((o) => o is TrashScore && o.uid == s.uid)) continue;
      const section = ScoreSection.details;
      final v = s.sections[section]!;
      final own = {
        section: SectionValue(
          at: v.at.add(const Duration(milliseconds: 1)),
          data: v.data,
        ),
      };
      final i = ops.indexWhere((o) => o is PutScore && o.score.uid == s.uid);
      if (i < 0) {
        ops.add(PutScore(s.copyWith(sections: own), isNew: false));
      } else {
        final op = ops[i] as PutScore;
        if (op.isNew || op.sections.contains(section)) continue;
        ops[i] = PutScore(
          op.score.copyWith(sections: {...op.score.sections, ...own}),
          isNew: false,
        );
      }
      plan.log.add(
        SyncEvent(
          SyncEventKind.updating,
          name: s.title,
          uid: s.uid,
          side: side,
          lane: Lane.details,
        ),
      );
    }
  }
}

/// Puts the old uids back in [plan]'s changes to [side], for a library that
/// keeps its own categories there ([left]).
void undoCategoryUids(
  SyncPlan plan,
  SyncSide side,
  bool Function(String library) left,
) {
  final back = [
    for (final c in plan.categoryUids[side]!)
      if (left(c.library)) c,
  ];
  if (back.isEmpty) return;
  const section = ScoreSection.details;
  final ops = plan.of(side).ops;
  SideScore old(SideScore s) => s.copyWith(
    sections: {
      ...s.sections,
      section: back.fold(
        s.sections[section]!,
        (v, c) => withCategoryUid(v, c.to, c.from)!,
      ),
    },
  );
  final renamed = plan.renamedValues[side]!;
  final others = plan.categoryUids[side]!.where((c) => !left(c.library));
  // Its values keep their uids.
  bool stays(SideScore s) {
    final values = (s.sections[section]!.data! as Map)['categories'];
    return !others.any((c) => (values as Map).containsKey(c.to));
  }

  for (final (i, op) in ops.indexed.toList().reversed) {
    if (op is! PutScore || !op.sections.contains(section)) continue;
    final s = op.isNew ? null : renamed[op.score.uid];
    if (s != null &&
        stays(s) &&
        s.sections[section]!.key == op.score.sections[section]!.key) {
      // That was all that changed.
      final rest = {...op.score.sections}..remove(section);
      if (rest.isEmpty) {
        ops.removeAt(i);
      } else {
        ops[i] = PutScore(op.score.copyWith(sections: rest), isNew: false);
      }
      continue;
    }
    ops[i] = PutScore(
      old(op.score),
      isNew: op.isNew,
      keepsNewer: op.keepsNewer,
    );
  }
  renamed
    ..removeWhere((_, s) => stays(s))
    ..updateAll((_, s) => old(s));
}
