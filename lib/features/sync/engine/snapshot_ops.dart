import '../../../core/models/score_section.dart';
import '../../reader/marks/button_score.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';
import 'items/group_items.dart';
import 'items/page_layout.dart';
import 'items/score_items.dart';
import 'records.dart';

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
/// buttons that open it, and setlist entries, with their records. Returns
/// the keys ([scoreKey], [groupKey]) of all that changed.
Set<String> renameScore(Snapshot s, String from, String to) {
  final changed = <String>{};
  String name(String n) => n.replaceAll(from, to);
  final before = {...s.trashed, ...s.scores};
  final after = {
    for (final x in before.values)
      if (x.uid == from)
        to: _renamedIn(x, from, to)
      else
        x.uid: _renamedIn(x, from, to),
  };
  for (final scores in [s.trashed, s.scores]) {
    for (final was in scores.values.toList()) {
      final uid = was.uid == from ? to : was.uid;
      var now = after[uid]!;
      if (identical(now, was)) continue;
      if (was.records case final records?) {
        now = now.copyWith(
          records: renamed(
            itemsOf(was, layoutOf(was, before)),
            itemsOf(now, layoutOf(now, after)),
            records,
            name,
          ),
        );
      }
      scores.remove(was.uid);
      scores[uid] = now;
      changed.add(scoreKey(uid));
    }
  }
  if (s.goneScores.remove(from) case final at?) s.goneScores[to] = at;
  if (s.bookOf.remove(from) case final book?) s.bookOf[to] = book;
  s.bookOf.updateAll((_, book) => book == from ? to : book);
  for (final g in s.setlists.values.toList()) {
    final entries = g.entries;
    final notes = g.setlistNotes;
    if (![
      ...entries.map((x) => x['u']),
      ...notes.map((n) => n['score']),
    ].contains(from)) {
      continue;
    }
    final now = g.copyWith(
      data: {
        ...g.data,
        'entries': [
          for (final x in entries) x['u'] == from ? {...x, 'u': to} : x,
        ],
        if (notes.isNotEmpty)
          setlistNotesKey: [
            for (final n in notes) n['score'] == from ? {...n, 'score': to} : n,
          ],
      },
    );
    s.setlists[g.uid] = rerecorded(GroupKind.setlist, g, now, name);
    changed.add(groupKey(GroupKind.setlist, g.uid));
  }
  return changed;
}

/// [now], which is [was] with the names of some items changed by [name],
/// with its records.
SideGroup rerecorded(
  GroupKind kind,
  SideGroup was,
  SideGroup now,
  String Function(String name) name,
) => was.records == null
    ? now
    : now.copyWith(
        records: renamed(
          itemsOfGroup(kind, was),
          itemsOfGroup(kind, now),
          was.records!,
          name,
        ),
      );

/// [s] with score [from] called [to]: itself, the score it's part of, and
/// what its buttons open.
SideScore _renamedIn(SideScore s, String from, String to) {
  var out = s.uid == from ? s.copyWith(uid: to) : s;
  if (s.parent == from) {
    out = out.copyWith(
      parent: to,
      sections: {
        ...s.sections,
        if (s.sections[ScoreSection.document] case final doc?)
          ScoreSection.document: _itemOf(doc, to),
      },
    );
  }
  final details = s.sections[ScoreSection.details];
  final data = details?.data;
  if (details == null || data is! Map || data['marks'] is! Map) return out;
  final marks = (data['marks'] as Map).cast<String, Object?>();
  final now = renameButtonScores(marks, (ref) => ref == from ? to : ref);
  if (identical(now, marks)) return out;
  return out.copyWith(
    sections: {
      ...out.sections,
      ScoreSection.details: SectionValue(
        at: details.at,
        data: {...data, 'marks': now},
        by: details.by,
      ),
    },
  );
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

/// Category [from] called [to] in [s]: in its library, and in the scores
/// with values in it, with their records. Returns the keys of all that
/// changed.
Set<String> renameCategory(Snapshot s, String from, String to) {
  final changed = <String>{};
  // The names it's in: c/<uid>, cv/<uid>/…, vorder/<uid>, v/<uid>/….
  String name(String n) =>
      n.split('/').map((part) => part == from ? to : part).join('/');
  for (final g in s.libraries.values.toList()) {
    final categories = g.data['categories'];
    if (categories is! List ||
        !categories.any((c) => c is Map && c['uid'] == from)) {
      continue;
    }
    final now = g.copyWith(
      data: {
        ...g.data,
        'categories': [
          for (final c in categories.cast<Map<Object?, Object?>>())
            c['uid'] == from ? {...c, 'uid': to} : c,
        ],
      },
    );
    s.libraries[g.uid] = rerecorded(GroupKind.library, g, now, name);
    changed.add(groupKey(GroupKind.library, g.uid));
  }
  final all = {...s.trashed, ...s.scores};
  for (final scores in [s.trashed, s.scores]) {
    for (final was in scores.values.toList()) {
      final v = was.sections[ScoreSection.details];
      final data = v?.data;
      if (data is! Map) continue;
      final values = data['categories'];
      if (values is! Map || !values.containsKey(from)) continue;
      final now = was.copyWith(
        sections: {
          ...was.sections,
          ScoreSection.details: SectionValue(
            at: v!.at,
            data: {
              ...data,
              'categories': {
                for (final e in values.entries)
                  e.key == from ? to : e.key: e.value,
              },
            },
            by: v.by,
          ),
        },
      );
      final layout = layoutOf(was, all);
      scores[was.uid] = was.records == null
          ? now
          : now.copyWith(
              records: renamed(
                itemsOf(was, layout),
                itemsOf(now, layout),
                was.records!,
                name,
              ),
            );
      changed.add(scoreKey(was.uid));
    }
  }
  return changed;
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
          records: old?.records,
        );
      case TrashScore(:final uid, :final at):
        s.scores.remove(uid);
        s.goneScores[uid] = at;
      case PutGroup(:final kind, :final group):
        final was = groupsOf(s, kind)[group.uid];
        groupsOf(s, kind)[group.uid] = group.copyWith(
          recovered: group.recovered ?? was?.recovered,
          records: was?.records,
        );
        goneOf(s, kind).remove(group.uid);
      case DeleteGroup(:final kind, :final uid, :final at):
        groupsOf(s, kind).remove(uid);
        goneOf(s, kind)[uid] = at;
    }
  }
  for (final MapEntry(key: uid, value: at) in plan.deleted.entries) {
    if (s.goneScores.containsKey(uid)) s.goneScores[uid] = at;
  }
  for (final MapEntry(:key, :value) in plan.records.entries) {
    final uid = key.substring(key.indexOf('/') + 1);
    if (key == scoreKey(uid)) {
      if (s.scores[uid] case final x?) {
        s.scores[uid] = x.copyWith(records: value);
      }
      continue;
    }
    for (final kind in GroupKind.values) {
      final group = groupsOf(s, kind)[uid];
      if (group == null || key != groupKey(kind, uid)) continue;
      groupsOf(s, kind)[uid] = group.copyWith(records: value);
    }
  }
  redateAll(s, plan.records.containsKey);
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
