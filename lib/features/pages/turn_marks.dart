import 'dart:ui';

import '../../core/models/score.dart';
import '../../core/widgets/score_document.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/stamps/stamp_kinds.dart';
import '../reader/marks/score_marks.dart';

/// Where [p] (page fractions) is once its page is turned clockwise by
/// [turns] quarter turns.
Offset turnPoint(Offset p, int turns) => switch (turns % 4) {
  1 => Offset(1 - p.dy, p.dx),
  2 => Offset(1 - p.dx, 1 - p.dy),
  3 => Offset(p.dy, 1 - p.dx),
  _ => p,
};

/// [r] (page fractions) once its page is turned: see [turnPoint].
Rect turnRect(Rect r, int turns) => Rect.fromPoints(
  turnPoint(r.topLeft, turns),
  turnPoint(r.bottomRight, turns),
);

/// Each page's width over height in [score]'s PDF, as shown.
Future<List<double>> pageAspects(Score score) async {
  final doc = await openScoreDocument(score);
  try {
    return [for (final p in doc.pages) p.width / p.height];
  } finally {
    await doc.dispose();
  }
}

/// [items] on a page that was [aspect] wide over high, once it's turned:
/// on the same music, at the same size on paper. Text and stamps stay
/// upright, in the middle of where they were.
List<InkItem> turnInk(List<InkItem> items, int turns, double aspect) {
  final odd = turns.isOdd;
  // Widths are in points on a page 800 wide, and the page is now as wide
  // as it was high.
  final widthBy = odd ? aspect : 1.0;
  final now = odd ? 1 / aspect : aspect;
  Offset point(Offset p) => turnPoint(p, turns);
  InkItem turn(InkItem i) {
    final turned = i.mapped(point, widthBy: widthBy);
    final hangs = switch (i.kind) {
      InkKind.text => true,
      // One that's plain words ("rit.").
      InkKind.stamp => stampExtent(i.text, i.width) == null,
      _ => false,
    };
    if (!hangs || i.points.isEmpty) return turned;
    // Text hangs from its top-left corner.
    final size = turned.boundsOn(now).size;
    final center = point(i.boundsOn(aspect).center);
    return turned.copyWith(
      points: [center - Offset(size.width / 2, size.height / 2)],
    );
  }

  return [for (final i in items) turn(i)];
}

/// After a page edit moved [ink] to its new pages ([order]: the old page
/// each shows): turns what's on the pages that were turned ([turns], for
/// each new page). [aspects] are the old pages'.
void turnScoreInk(
  ScoreInk ink,
  List<int?> order,
  List<int> turns,
  List<double> aspects,
) {
  for (final (page, from) in order.indexed) {
    if (from == null || turns[page] == 0 || ink.on(page).isEmpty) continue;
    final aspect = from < aspects.length ? aspects[from] : 1.0;
    ink.pages[page] = turnInk(ink.on(page), turns[page], aspect);
  }
  // Undone, a step would put back ink as it was before the turn.
  ink
    ..aspectOf = null
    ..forgetSteps()
    ..saveLayers();
}

/// The same for [marks], already moved to their new pages. What belongs
/// to the old shape of a turned page goes: its zoom, its systems (found
/// again by Reflow) and, turned sideways, its split.
void turnScoreMarks(ScoreMarks marks, List<int> turns) {
  int on(int page) => page < turns.length ? turns[page] : 0;
  marks.pageChanges++;
  for (final l in marks.links) {
    l
      ..at = turnPoint(l.at, on(l.from))
      ..landing = turnPoint(l.landing, on(l.to));
  }
  for (final b in marks.buttons) {
    b.at = turnPoint(b.at, on(b.page));
  }
  final pastes = [
    for (final p in marks.pastes) _turnPaste(p, on(p.from), on(p.page)),
  ];
  marks.pastes
    ..clear()
    ..addAll(pastes);
  final cuts = [
    for (final c in marks.cuts)
      (page: c.page, rect: turnRect(c.rect, on(c.page))),
  ];
  marks.cuts
    ..clear()
    ..addAll(cuts);
  for (final (page, t) in turns.indexed) {
    if (t == 0) continue;
    if (marks.crops[page] case final r?) marks.crops[page] = turnRect(r, t);
    if (marks.splits.remove(page) case final s? when t == 2) {
      marks.splits[page] = 1 - s;
    }
    marks.zones.remove(page);
    marks.zooms.remove(page);
    marks.landscapeZooms.remove(page);
  }
  marks.changed();
}

/// [p] with its source page turned by [from] and the page it's on by [to]:
/// in the middle of where it was.
PastedMusic _turnPaste(PastedMusic p, int from, int to) {
  if (from == 0 && to == 0) return p;
  final rect = turnRect(p.rect, from);
  final center = turnPoint((p.at & p.rect.size).center, to);
  return PastedMusic(
    from: p.from,
    rect: rect,
    page: p.page,
    at: center - Offset(rect.width / 2, rect.height / 2),
  );
}
