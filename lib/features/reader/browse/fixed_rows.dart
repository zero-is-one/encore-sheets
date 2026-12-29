import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// How tall a list's rows are, measured on one of them ([fixedRows]'s
/// `prototype`) and shared by the list's sections, so a list of many
/// sections doesn't lay a row out for each.
class RowHeight {
  double _height = 0;
}

/// A sliver of [count] list rows that are all as tall as [prototype], each
/// followed by a [gap]. The list lays out without measuring every row, and
/// a jump (the index rail) knows where each one is. Rows are one line of
/// text each, so one row measured at the device's text size fits all.
///
/// In a list of several sections, give each the same [height] and only the
/// first a [prototype]: the rest are as tall as it measured.
Widget fixedRows({
  required int count,
  required double gap,
  required Widget Function(int i) row,
  Widget? prototype,
  RowHeight? height,
}) {
  assert(prototype != null || height != null, 'nothing says how tall');
  if (count == 0) return const SliverToBoxAdapter();
  Widget spaced(Widget child) => Padding(
    padding: EdgeInsets.only(bottom: gap),
    child: child,
  );
  Widget? item(BuildContext _, int i) => spaced(row(i));
  if (prototype == null) {
    return _MeasuredRows(
      height: height!,
      delegate: SliverChildBuilderDelegate(item, childCount: count),
    );
  }
  final measured = spaced(prototype);
  return SliverPrototypeExtentList.builder(
    itemCount: count,
    prototypeItem: height == null
        ? measured
        : _MeasureRow(into: height, child: measured),
    itemBuilder: item,
  );
}

/// Its child is the row a [RowHeight] measures.
class _MeasureRow extends SingleChildRenderObjectWidget {
  const _MeasureRow({required this.into, super.child});

  final RowHeight into;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureRow(into);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureRow renderObject,
  ) => renderObject.into = into;
}

class _RenderMeasureRow extends RenderProxyBox {
  _RenderMeasureRow(this._into);

  RowHeight _into;
  set into(RowHeight v) {
    if (identical(v, _into)) return;
    _into = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    _into._height = size.height;
  }
}

/// Rows as tall as [height] measured. The section it is measured in is laid
/// out before these; when it changes, so does where these start, which lays
/// them out again.
///
/// Out of reach below the screen it has no rows at all: Flutter's own lists
/// always build their first, one more for each section of a long list.
class _MeasuredRows extends SliverMultiBoxAdaptorWidget {
  const _MeasuredRows({required this.height, required super.delegate});

  final RowHeight height;

  @override
  RenderSliverMultiBoxAdaptor createRenderObject(BuildContext context) =>
      _RenderMeasuredRows(
        childManager: context as SliverMultiBoxAdaptorElement,
        height: height,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasuredRows renderObject,
  ) => renderObject.height = height;
}

class _RenderMeasuredRows extends RenderSliverFixedExtentBoxAdaptor {
  _RenderMeasuredRows({required super.childManager, required this._height});

  RowHeight _height;
  set height(RowHeight v) {
    if (identical(v, _height)) return;
    _height = v;
    markNeedsLayout();
  }

  @override
  double get itemExtent => _height._height;

  @override
  void performLayout() {
    if (constraints.remainingCacheExtent > 0) return super.performLayout();
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    if (firstChild != null) collectGarbage(childCount, 0);
    final extent = itemExtent * childManager.childCount;
    geometry = SliverGeometry(scrollExtent: extent, maxPaintExtent: extent);
    childManager.didFinishLayout();
  }
}
