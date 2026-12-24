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
/// is on it: in the margin or between two pages they'd be out of reach.
List<InkItem> inkOnPage(List<InkItem> items, double aspect) {
  if (items.isEmpty) return items;
  var r = items.first.boundsOn(aspect);
  for (final i in items.skip(1)) {
    r = r.expandToInclude(i.boundsOn(aspect));
  }
  final c = r.center;
  final by = Offset(c.dx.clamp(0, 1), c.dy.clamp(0, 1)) - c;
  return by == Offset.zero ? items : [for (final i in items) i.moved(by)];
}

List<InkItem> _scaleDown(List<InkItem> items, double k) => k == 1
    ? items
    : [for (final i in items) i.mapped((p) => Offset(p.dx, p.dy * k))];
