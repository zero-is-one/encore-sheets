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

/// Part [section] of a score ([v]) with what's made for its pages, bookmarks
/// and page turns, as in [on]: those pages are the ones shown.
SectionValue? partOnPages(
  ScoreSection section,
  SectionValue? v,
  SectionValue? on,
) => switch (section) {
  ScoreSection.document || ScoreSection.annotations => on,
  ScoreSection.details => marksOfDetails(v, on),
  ScoreSection.audio => _withPart(
    v,
    sameRecording(v?.data, on?.data) ? on : null,
    'cues',
    null,
  ),
  _ => v,
};

/// Whether score [mine] has markings ([ink]) or marks of its own that would
/// end up on other music with the other side's PDF: not the ones that side
/// ([theirs]; null: it doesn't have the score) has.
bool marksWouldMove(SideScore mine, SideScore? theirs, {required bool ink}) {
  if (ink) {
    const section = ScoreSection.annotations;
    final (a, b) = (mine.sections[section], theirs?.sections[section]);
    return inkPagesOf(a?.data).isNotEmpty && !sameInk(a, b);
  }
  Object? marks(SideScore? s) =>
      switch (s?.sections[ScoreSection.details]?.data) {
        {'marks': final Map<Object?, Object?> m} when m.isNotEmpty => m,
        _ => null,
      };
  final own = marks(mine);
  return own != null && contentKey(own) != contentKey(marks(theirs));
}

/// Whether [ops] leave a piece of score [uid] where the other side's PDF
/// goes that this side doesn't have ([theirs]; [had] there): nothing says
/// which of the new pages it would be on.
bool leavesPieces(
  String uid,
  List<SyncOp> ops,
  Map<String, SideScore> had,
  Map<String, SideScore> theirs,
) => had.values.any(
  (s) =>
      s.parent == uid &&
      !theirs.containsKey(s.uid) &&
      !ops.any((o) => o is TrashScore && o.uid == s.uid),
);

/// Changes [ops] for a side that keeps the pages score [uid] shows ([had]:
/// it and its pieces, as they are there): what was made for the other
/// side's pages is taken out, new pieces too. The rest of their details and
/// audio still goes, with the marks and page turns they have there.
void holdPages(String uid, List<SyncOp> ops, Map<String, SideScore> had) {
  for (final (i, op) in ops.indexed.toList().reversed) {
    if (op is! PutScore) continue;
    if (op.isNew) {
      if (op.score.parent == uid) ops.removeAt(i);
      continue;
    }
    final own = had[op.score.uid];
    if (own == null) continue;
    final parts = <ScoreSection, SectionValue>{};
    for (final MapEntry(key: section, value: v) in op.score.sections.entries) {
      final was = own.sections[section];
      final now = partOnPages(section, v, was);
      if (now != null && now.key != was?.key) parts[section] = now;
    }
    if (parts.isEmpty) {
      ops.removeAt(i);
    } else {
      ops[i] = PutScore(op.score.copyWith(sections: parts), isNew: false);
    }
  }
}

/// Takes the log lines of new scores and of changes to scores that [plan]
/// doesn't make any more out of it.
void dropUndone(SyncPlan plan) {
  final done = {
    for (final side in SyncSide.values)
      for (final o in plan.of(side).ops)
        if (o is PutScore)
          if (o.isNew)
            (side, o.score.uid, null)
          else
            for (final section in o.score.sections.keys)
              (side, o.score.uid, laneOf(section)),
  };
  plan.log.removeWhere(
    (e) =>
        (e.kind == SyncEventKind.updating || e.kind == SyncEventKind.adding) &&
        !done.contains((e.side, e.uid, e.lane)),
  );
}

/// Whether tracks [a] and [b] are the same recording: by their files, or
/// (a side doesn't tell which it has) their names and lengths.
bool sameRecording(Object? a, Object? b) {
  if (a is! Map || b is! Map) return false;
  final (x, y) = (FileRef.inData(a, 'file'), FileRef.inData(b, 'file'));
  return x != null && y != null
      ? x.hash == y.hash
      : a['name'] == b['name'] && a['ms'] == b['ms'];
}
