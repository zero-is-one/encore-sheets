import 'package:flutter/widgets.dart';

import 'page_renders.dart';

/// How much sharper than its size on screen the pages under it are drawn
/// ([CachedPageView]): a zoomed page is enlarged after it's drawn, so at
/// twice the zoom it needs twice the pixels to stay crisp. Pages with none
/// above them are drawn as they fit (1).
///
/// The reader changes it only once a pinch or pan settles: while the page
/// moves it keeps the drawing it has, and the sharper one replaces it when
/// ready. Only the pages under it build again when it changes.
///
/// A [sharpness] given outright (a page beside the one showing, at the
/// zoom it will show at) stands in for the [notifier]'s value.
class PageSharpness extends InheritedNotifier<ValueNotifier<double>> {
  const PageSharpness({
    required ValueNotifier<double> super.notifier,
    required super.child,
    this.demand = PageRenderDemand.visible,
    this.sharpness,
    super.key,
  });

  final PageRenderDemand demand;
  final double? sharpness;

  @override
  bool updateShouldNotify(PageSharpness oldWidget) =>
      oldWidget.demand != demand ||
      oldWidget.sharpness != sharpness ||
      super.updateShouldNotify(oldWidget);

  static PageRenderDemand demandOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageSharpness>()?.demand ??
      PageRenderDemand.visible;

  /// The sharpness for [context]'s pages (1 when none is set), and builds
  /// them again when it changes.
  static double of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<PageSharpness>();
    return s?.sharpness ?? s?.notifier?.value ?? 1;
  }

  /// The steps a zoom is drawn at, so near zooms share one drawing.
  static const steps = [1.0, 1.5, 2.0, 3.0, 4.0];

  /// The sharpness a page zoomed to [zoom] is drawn at: the smallest step
  /// at least as large (give or take a little), at most the last.
  static double forZoom(double zoom) {
    for (final s in steps) {
      if (zoom <= s + 0.05) return s;
    }
    return steps.last;
  }
}
