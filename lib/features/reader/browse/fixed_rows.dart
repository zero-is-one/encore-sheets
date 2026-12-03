import 'package:material_ui/material_ui.dart';

/// A sliver of [count] list rows that are all as tall as [prototype], each
/// followed by a [gap]. The list lays out without measuring every row, and
/// a jump (the index rail) knows where each one is. Rows are one line of
/// text each, so one row measured at the device's text size fits all.
Widget fixedRows({
  required int count,
  required double gap,
  required Widget prototype,
  required Widget Function(int i) row,
}) {
  if (count == 0) return const SliverToBoxAdapter();
  Widget spaced(Widget child) => Padding(
    padding: EdgeInsets.only(bottom: gap),
    child: child,
  );
  return SliverPrototypeExtentList.builder(
    itemCount: count,
    prototypeItem: spaced(prototype),
    itemBuilder: (_, i) => spaced(row(i)),
  );
}
