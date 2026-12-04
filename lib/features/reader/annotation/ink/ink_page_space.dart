import 'dart:ui';

import '../../../../core/pdf/page_shape.dart';
import 'ink_model.dart';

/// [pages]' ink, saved in fractions of the old Letter-shaped page box, in
/// fractions of each page ([aspectOf] gives a 0-based page's width over
/// height). Line widths and font sizes keep the size they showed at.
Map<int, List<InkItem>> inkToPageSpace(
  Map<int, List<InkItem>> pages,
  double Function(int page) aspectOf,
) => {
  for (final e in pages.entries)
    e.key: _convert(e.value, SheetToPage(aspectOf(e.key))),
};

List<InkItem> _convert(List<InkItem> items, SheetToPage to) => to.isIdentity
    ? items
    : [for (final i in items) i.mapped(to.point, widthBy: 1 / to.kx)];

/// Saved stamps keep their ink on a Letter-shaped page (fractions of its
/// width across and of its height down). [items] from a page of [aspect]
/// into that frame, or back out of it onto one.
List<InkItem> inkToLetter(List<InkItem> items, double aspect) =>
    _scaleDown(items, letterAspect / aspect);

List<InkItem> inkFromLetter(List<InkItem> items, double aspect) =>
    _scaleDown(items, aspect / letterAspect);

List<InkItem> _scaleDown(List<InkItem> items, double k) => k == 1
    ? items
    : [for (final i in items) i.mapped((p) => Offset(p.dx, p.dy * k))];
