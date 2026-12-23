import '../../../core/models/score_section.dart';
import '../../reader/marks/button_score.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';

/// [s]'s setlists, libraries or papers, by uid.
Map<String, SideGroup> groupsOf(Snapshot s, GroupKind k) => switch (k) {
  GroupKind.setlist => s.setlists,
  GroupKind.library => s.libraries,
  GroupKind.paper => s.papers,
};

/// Those deleted on [s], and when.
Map<String, DateTime> goneOf(Snapshot s, GroupKind k) => switch (k) {
  GroupKind.setlist => s.goneSetlists,
  GroupKind.library => s.goneLibraries,
  GroupKind.paper => s.gonePapers,
};

/// Renames score [from] to [to] in [s]: the score, items made from it,
/// buttons that open it, and setlist entries.
void renameScore(Snapshot s, String from, String to) {
  final score = s.scores.remove(from);
  if (score != null) s.scores[to] = score.copyWith(uid: to);
  for (final e in [...s.scores.entries]) {
    if (e.value.parent != from) continue;
    s.scores[e.key] = SideScore(
      uid: e.value.uid,
      title: e.value.title,
      parent: to,
      sections: {
        ...e.value.sections,
        if (e.value.sections[ScoreSection.document] case final doc?)
          ScoreSection.document: _itemOf(doc, to),
      },
    );
  }
  for (final e in [...s.scores.entries]) {
    final details = e.value.sections[ScoreSection.details];
    final data = details?.data;
    if (details == null || data is! Map || data['marks'] is! Map) continue;
    final marks = (data['marks'] as Map).cast<String, Object?>();
    final now = renameButtonScores(marks, (ref) => ref == from ? to : ref);
    if (identical(now, marks)) continue;
    s.scores[e.key] = SideScore(
      uid: e.value.uid,
      title: e.value.title,
      parent: e.value.parent,
      sections: {
        ...e.value.sections,
        ScoreSection.details: SectionValue(
          at: details.at,
          data: {...data, 'marks': now},
          by: details.by,
        ),
      },
    );
  }
  for (final e in [...s.setlists.entries]) {
    final g = e.value;
    final entries = g.entries;
    if (!entries.any((x) => x['u'] == from)) continue;
    s.setlists[e.key] = SideGroup(
      uid: g.uid,
      name: g.name,
      at: g.at,
      recovered: g.recovered,
      data: {
        ...g.data,
        'entries': [
          for (final x in entries) x['u'] == from ? {...x, 'u': to} : x,
        ],
      },
    );
  }
}

/// An item's document [doc] with [parent] as the score it's part of: the
/// other side reads it from there.
SectionValue _itemOf(SectionValue doc, String parent) {
  final data = doc.data;
  if (data is! Map || data['item'] is! Map) return doc;
  return SectionValue(
    at: doc.at,
    data: {
      ...data,
      'item': {...data['item'] as Map, 'parent': parent},
    },
    by: doc.by,
  );
}

/// [s] with [plan]'s changes made, as a folder holds the library after a
/// sync. Files and stamps are only referred to here.
void applyToSnapshot(Snapshot s, SidePlan plan) {
  for (final op in plan.ops) {
    switch (op) {
      case ReUid(:final from, :final to):
        renameScore(s, from, to);
      case PutScore(:final score):
        final old = s.scores[score.uid];
        s.goneScores.remove(score.uid);
        s.scores[score.uid] = SideScore(
          uid: score.uid,
          title: score.title,
          parent: score.parent,
          sections: {...?old?.sections, ...score.sections},
        );
      case TrashScore(:final uid, :final at):
        s.scores.remove(uid);
        s.goneScores[uid] = at;
      case PutGroup(:final kind, :final group):
        final was = groupsOf(s, kind)[group.uid]?.recovered;
        groupsOf(s, kind)[group.uid] = group.recovered == null && was != null
            ? group.recoveredAt(was)
            : group;
        goneOf(s, kind).remove(group.uid);
      case DeleteGroup(:final kind, :final uid, :final at):
        groupsOf(s, kind).remove(uid);
        goneOf(s, kind)[uid] = at;
    }
  }
  s.stamps.addAll(plan.stamps);
  s.layers.addAll(plan.layers);
  // Stamps no annotation uses any more are dropped.
  final used = <String>{};
  for (final sc in s.scores.values) {
    final ink = sc.sections.values.map((v) => v.data).toList();
    used.addAll(_stampIds(ink));
  }
  s.stamps.removeWhere((id, _) => !used.contains(id));
}

Set<String> _stampIds(Object? data) {
  final out = <String>{};
  void walk(Object? v) {
    switch (v) {
      case final Map<Object?, Object?> m:
        if (m['k'] == 'stamp' && m['t'] is String) out.add(m['t']! as String);
        m.values.forEach(walk);
      case final List<Object?> l:
        l.forEach(walk);
    }
  }

  walk(data);
  return out;
}
