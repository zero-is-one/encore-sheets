import 'package:flutter/widgets.dart';

import '../../../core/pdf/page_renders.dart';
import '../../../core/pdf/page_sharpness.dart';

/// Slivers also mount pages outside the viewport. Reprioritize those
/// requests only when a page crosses an edge or travel reverses.
class ScrollPageDemand extends StatefulWidget {
  const ScrollPageDemand({
    required this.forward,
    required this.top,
    required this.height,
    required this.sharpness,
    required this.child,
    super.key,
  });

  final bool Function() forward;
  final double top;
  final double height;
  final ValueNotifier<double> sharpness;
  final Widget child;

  @override
  State<ScrollPageDemand> createState() => _ScrollPageDemandState();
}

class _ScrollPageDemandState extends State<ScrollPageDemand> {
  ScrollPosition? _position;
  PageRenderDemand? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.of(context).position;
    if (_position == position) return;
    _position?.removeListener(_update);
    _position = position..addListener(_update);
  }

  PageRenderDemand get _demand {
    final p = _position!;
    if (!p.hasPixels || !p.hasViewportDimension) {
      return PageRenderDemand.visible;
    }
    final above = widget.top + widget.height <= p.pixels;
    final below = widget.top >= p.pixels + p.viewportDimension;
    if (!above && !below) return PageRenderDemand.visible;
    // Other slivers may keep their first child far outside the cache.
    final gap = below
        ? widget.top - p.pixels - p.viewportDimension
        : p.pixels - widget.top - widget.height;
    return gap < p.viewportDimension && below == widget.forward()
        ? PageRenderDemand.incoming
        : PageRenderDemand.nearby;
  }

  void _update() {
    if (_shown != _demand) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final demand = _shown = _demand;
    return PageSharpness(
      notifier: widget.sharpness,
      demand: demand,
      child: widget.child,
    );
  }

  @override
  void dispose() {
    _position?.removeListener(_update);
    super.dispose();
  }
}
