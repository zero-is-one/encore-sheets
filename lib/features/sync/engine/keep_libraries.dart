import '../../../core/models/score_section.dart';
import '../model/details_view.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import 'hold_pages.dart' show dropUndone;

/// The libraries [side] has once [plan] is carried out.
Set<String> _librariesAfter(SyncPlan plan, SyncSide side) =>
    {
      ...plan.shelves[side]!.libraries.keys,
      for (final o in plan.of(side).ops)
        if (o case PutGroup(kind: GroupKind.library, :final group)) group.uid,
    }..removeAll([
      for (final o in plan.of(side).ops)
        if (o case DeleteGroup(kind: GroupKind.library, :final uid)) uid,
    ]);

/// Leaves the scores and setlists [plan] changes in a library they're in on
/// a side, where they'd be in none it has: the one they go to doesn't come
/// along (new ones aren't added), or the one they leave was only deleted on
/// the other side and stays here. New scores only in libraries that don't
/// come along, or that don't say which they're in, are put in the side's
/// first one meanwhile; not in a folder, where nobody looks: other devices
/// would take it for a choice.
void keepLibraries(SyncPlan plan) {
  final after = {for (final s in SyncSide.values) s: _librariesAfter(plan, s)};
  var dropped = false;
  for (final side in SyncSide.values) {
    final (mine, theirs) = (after[side]!, after[side.other]!);
    final had = plan.shelves[side]!;
    final ops = plan.of(side).ops;
    for (final (i, op) in ops.indexed.toList().reversed) {
      switch (op) {
        case PutScore(isNew: true, :final score):
          const section = ScoreSection.groups;
          final v = score.sections[section];
          final want = librariesIn(v?.data);
          if (v != null && want.isEmpty ||
              side == SyncSide.there && plan.thereIsFolder ||
              mine.isEmpty ||
              want.any(mine.contains)) {
            continue;
          }
          plan.lentLibraries[score.uid] = mine.first;
          ops[i] = PutScore(
            score.copyWith(
              sections: {
                ...score.sections,
                // The side it comes from has the newer.
                section: SectionValue(
                  at: (v?.at ?? DateTime.utc(1970)).subtract(
                    const Duration(milliseconds: 1),
                  ),
                  data: {
                    'libraries': [...want, mine.first]..sort(),
                  },
                ),
              },
            ),
            isNew: true,
            keepsNewer: op.keepsNewer,
          );
        case PutScore(isNew: false, :final score):
          const section = ScoreSection.groups;
          final v = score.sections[section];
          final own = had.scores[score.uid];
          if (v == null || own == null) continue;
          final want = librariesIn(v.data);
          final lost = want.isNotEmpty && !want.any(mine.contains);
          final kept = {
            for (final l in own)
              if (!want.contains(l) &&
                  mine.contains(l) &&
                  (lost || !theirs.contains(l)))
                l,
          };
          if (kept.isEmpty) continue;
          final all = {...want, ...kept};
          final parts = {...score.sections}..remove(section);
          if (all.length != own.length || !own.containsAll(all)) {
            parts[section] = SectionValue(
              at: v.at,
              data: {'libraries': all.toList()..sort()},
            );
          }
          if (parts.isEmpty) {
            ops.removeAt(i);
          } else {
            ops[i] = PutScore(score.copyWith(sections: parts), isNew: false);
          }
          dropped = true;
        case PutGroup(kind: GroupKind.setlist, isNew: false, :final group):
          final own = had.setlists[group.uid];
          final l = own?.data['library'] ?? '';
          final want = group.data['library'] ?? '';
          if (l == '' || l == want || !mine.contains(l)) continue;
          if (want == '' ? theirs.contains(l) : mine.contains(want)) continue;
          final now = SideGroup(
            uid: group.uid,
            name: group.name,
            at: group.at,
            recovered: group.recovered,
            data: {...group.data, 'library': l},
          );
          if (now.key != own!.key) {
            ops[i] = PutGroup(GroupKind.setlist, now, isNew: false);
            continue;
          }
          ops.removeAt(i);
          plan.log.removeWhere(
            (e) =>
                e.kind == SyncEventKind.updatingGroup &&
                e.side == side &&
                e.uid == group.uid,
          );
        case _:
          break;
      }
    }
  }
  if (dropped) dropUndone(plan);
}
