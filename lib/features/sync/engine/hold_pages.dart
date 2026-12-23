import '../../../core/models/score_section.dart';
import '../model/canonical.dart';
import '../model/ink_parts.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import 'ink_merge.dart' show sameInk;

/// Details [v] with the marks (bookmarks, links, crops…) of [marks], as
/// changed [at]; without any when that's null.
SectionValue? marksOfDetails(
  SectionValue? v,
  SectionValue? marks, {
  DateTime? at,
}) => _withPart(v, marks, 'marks', at);

SectionValue? _withPart(
  SectionValue? v,
  SectionValue? from,
  String part,
  DateTime? at,
) {
  if (v == null || v.data is! Map) return v;
  final data = {...(v.data! as Map).cast<String, Object?>()}..remove(part);
  if (from?.data case final Map<Object?, Object?> m) {
    if (m[part] case final p?) data[part] = p;
  }
  return SectionValue(at: at ?? v.at, data: data, by: v.by);
}

/// Whether score [mine] has markings ([ink]) or marks of its own that would
/// end up on other music with the other side's PDF: not the ones that side
/// ([theirs]) has.
bool marksWouldMove(SideScore mine, SideScore? theirs, {required bool ink}) {
  if (theirs == null) return false;
  if (ink) {
    const section = ScoreSection.annotations;
    final (a, b) = (mine.sections[section], theirs.sections[section]);
    return inkPagesOf(a?.data).isNotEmpty && !sameInk(a, b);
  }
  Object? marks(SideScore s) =>
      switch (s.sections[ScoreSection.details]?.data) {
        {'marks': final Map<Object?, Object?> m} when m.isNotEmpty => m,
        _ => null,
      };
  final own = marks(mine);
  return own != null && contentKey(own) != contentKey(marks(theirs));
}

/// Changes [ops] for a side that keeps the pages its scores show ([had]: a
/// score and its pieces, as they are there): what was made for the other
/// side's pages is taken out. The rest of their details and audio still
/// goes, with the marks and page turns they have there.
void holdPages(List<SyncOp> ops, Map<String, SideScore> had) {
  for (final (i, op) in ops.indexed.toList().reversed) {
    if (op is! PutScore || op.isNew) continue;
    final own = had[op.score.uid];
    if (own == null) continue;
    final parts = <ScoreSection, SectionValue>{};
    for (final MapEntry(key: section, value: v) in op.score.sections.entries) {
      final was = own.sections[section];
      final now = switch (section) {
        ScoreSection.document || ScoreSection.annotations => null,
        ScoreSection.details => marksOfDetails(v, was),
        ScoreSection.audio => _withPart(
          v,
          _sameTrack(v, was) ? was : null,
          'cues',
          null,
        ),
        _ => v,
      };
      if (now != null && now.key != was?.key) parts[section] = now;
    }
    if (parts.isEmpty) {
      ops.removeAt(i);
    } else {
      ops[i] = PutScore(op.score.copyWith(sections: parts), isNew: false);
    }
  }
}

/// Takes the log lines of changes to scores that [plan] doesn't make any
/// more out of it.
void dropUndone(SyncPlan plan) {
  final done = {
    for (final side in SyncSide.values)
      for (final o in plan.of(side).ops)
        if (o is PutScore)
          for (final section in o.score.sections.keys)
            (side, o.score.uid, laneOf(section)),
  };
  plan.log.removeWhere(
    (e) =>
        e.kind == SyncEventKind.updating &&
        !done.contains((e.side, e.uid, e.lane)),
  );
}

bool _sameTrack(SectionValue a, SectionValue? b) => switch ((a.data, b?.data)) {
  (final Map<Object?, Object?> x, final Map<Object?, Object?> y) =>
    x['name'] == y['name'] && x['ms'] == y['ms'],
  _ => false,
};
