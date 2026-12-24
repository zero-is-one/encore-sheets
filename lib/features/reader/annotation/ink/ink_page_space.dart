import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/pdf/page_shape.dart';
import 'ink_geometry.dart' show lineMeets;
import 'ink_lasso.dart' show insideLoop;
import 'ink_model.dart';
import 'ink_text_metrics.dart';

/// Saved stamps keep their ink on a Letter-shaped page (fractions of its
/// width across and of its height down). [items] from a page of [aspect]
/// into that frame, or back out of it onto one.
List<InkItem> inkToLetter(List<InkItem> items, double aspect) =>
    _scaleDown(items, letterAspect / aspect);

List<InkItem> inkFromLetter(List<InkItem> items, double aspect) =>
    _scaleDown(items, aspect / letterAspect);

/// [items] from a page of [from] (width over height) as they'd be on one of
/// [to]: as wide across it, and in the same shape.
List<InkItem> inkBetween(List<InkItem> items, double from, double to) =>
    _scaleDown(items, to / from);

/// [items] let go on a page of [aspect], moved together so that their middle
/// is on it: in the margin or between two pages they'd be out of reach. If
/// no ink is on it even so (their middle may lie between them, or inside a
/// bend), as far as it takes to have them all there, or at least some.
List<InkItem> inkOnPage(List<InkItem> items, double aspect) {
  if (items.isEmpty) return items;
  final bounds = [for (final i in items) i.boundsOn(aspect)];
  final all = bounds.reduce((a, b) => a.expandToInclude(b));
  final c = all.center;
  var by = Offset(c.dx.clamp(0, 1), c.dy.clamp(0, 1)) - c;
  bool reachable(Offset by) => items.any((i) => _onPage(i, by, aspect));
  if (!reachable(by)) by = _ontoPage(all);
  if (!reachable(by)) {
    by = [
      for (final (n, i) in items.indexed)
        if (_onPage(i, _ontoPage(bounds[n]), aspect))
          _ontoPage(bounds[n])
        else
          // Larger than the page: a point of it, a little way in.
          for (final p in i.points)
            Offset(p.dx.clamp(0.05, 0.95), p.dy.clamp(0.05, 0.95)) - p,
    ].fold(null, (a, b) => a == null || b.distance < a.distance ? b : a)!;
  }
  return by == Offset.zero ? items : [for (final i in items) i.moved(by)];
}

/// Whether anything of [i], moved [by], is on a page of [aspect]: what's
/// drawn, not the paper its box takes in.
bool _onPage(InkItem i, Offset by, double aspect) {
  if (i.points.isEmpty) return true;
  // A line along the very edge is.
  final page = const Rect.fromLTWH(0, 0, 1, 1).shift(-by).inflate(1e-6);
  if (i.isStroke && !i.style.box) {
    return lineMeets(page, i.points) ||
        i.isFilledShape && insideLoop(page.center, i.points);
  }
  if (i.kind != InkKind.text || i.style.fill != null || i.style.border) {
    return page.overlaps(i.boundsOn(aspect));
  }
  // Text on clear paper: its lines, as for a tap on it.
  final o = i.points.first;
  return inkTextExtent(i.text, i.width, i.style).lines.any(
    (r) => page.overlaps(
      Rect.fromLTWH(
        o.dx + r.left / 800,
        o.dy + r.top / 800 * aspect,
        r.width / 800,
        r.height / 800 * aspect,
      ),
    ),
  );
}

/// How far [r] has to go to lie on the page, or where it's larger, to have
/// its middle there.
Offset _ontoPage(Rect r) {
  double by(double from, double to) => to - from > 1
      ? ((from + to) / 2).clamp(0.0, 1.0) - (from + to) / 2
      : from < 0
      ? -from
      : math.min(0, 1 - to);
  return Offset(by(r.left, r.right), by(r.top, r.bottom));
}

List<InkItem> _scaleDown(List<InkItem> items, double k) => k == 1
    ? items
    : [for (final i in items) i.mapped((p) => Offset(p.dx, p.dy * k))];
