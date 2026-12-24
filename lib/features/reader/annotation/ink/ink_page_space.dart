import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/pdf/page_shape.dart';
import 'ink_model.dart';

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
/// none of them is on it even so (their middle may lie between them), as far
/// as it takes to have them all there, or at least one.
List<InkItem> inkOnPage(List<InkItem> items, double aspect) {
  if (items.isEmpty) return items;
  final bounds = [for (final i in items) i.boundsOn(aspect)];
  final all = bounds.reduce((a, b) => a.expandToInclude(b));
  final c = all.center;
  var by = Offset(c.dx.clamp(0, 1), c.dy.clamp(0, 1)) - c;
  const page = Rect.fromLTWH(0, 0, 1, 1);
  bool reachable(Offset by) => bounds.any((b) => b.shift(by).overlaps(page));
  if (!reachable(by)) by = _ontoPage(all);
  if (!reachable(by)) {
    by = bounds
        .map(_ontoPage)
        .reduce((a, b) => b.distance < a.distance ? b : a);
  }
  return by == Offset.zero ? items : [for (final i in items) i.moved(by)];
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
