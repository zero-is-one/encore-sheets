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

List<InkItem> _scaleDown(List<InkItem> items, double k) => k == 1
    ? items
    : [for (final i in items) i.mapped((p) => Offset(p.dx, p.dy * k))];
