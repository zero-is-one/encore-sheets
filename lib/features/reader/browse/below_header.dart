import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Where a list panel's header ends, measured as it is laid out, so
/// [BelowHeader] can sit under it in the same frame (no frame where the
/// index rail is missing or in the wrong place).
class HeaderHeight {
  double? _height;
  RenderBelowHeader? _below;
}

/// Its child is the header [HeaderHeight] measures.
class ReportHeaderHeight extends SingleChildRenderObjectWidget {
  const ReportHeaderHeight({required this.into, super.child, super.key});

  final HeaderHeight into;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderReportHeight(into);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderReportHeight renderObject,
  ) => renderObject.into = into;
}

/// Measures its child for a [HeaderHeight].
class RenderReportHeight extends RenderProxyBox {
  RenderReportHeight(this.into);

  HeaderHeight into;

  @override
  void performLayout() {
    super.performLayout();
    if (size.height == into._height) return;
    into._height = size.height;
    // Laid out later in the same pass it reads the new height itself;
    // if only the header changed, it lays out again next frame.
    final below = into._below;
    if (below == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (below.attached) below.markNeedsLayout();
    });
  }
}

/// Fills its space below the header [from] measures, plus [gap]. Place it
/// after the header in paint order, so the header is laid out first.
class BelowHeader extends SingleChildRenderObjectWidget {
  const BelowHeader({
    required this.from,
    required this.gap,
    super.child,
    super.key,
  });

  final HeaderHeight from;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderBelowHeader(from, gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderBelowHeader renderObject,
  ) => renderObject
    ..from = from
    ..gap = gap;
}

/// Lays its child out below a [HeaderHeight].
class RenderBelowHeader extends RenderShiftedBox {
  RenderBelowHeader(this._from, this._gap) : super(null) {
    _from._below = this;
  }

  HeaderHeight _from;
  set from(HeaderHeight v) {
    if (identical(v, _from)) return;
    _from = v.._below = this;
    markNeedsLayout();
  }

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  @override
  void detach() {
    if (identical(_from._below, this)) _from._below = null;
    super.detach();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _from._below = this;
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final kid = child;
    if (kid == null) return;
    final top = math.min(size.height, (_from._height ?? 0) + _gap);
    kid.layout(BoxConstraints.tight(Size(size.width, size.height - top)));
    (kid.parentData! as BoxParentData).offset = Offset(0, top);
  }
}
