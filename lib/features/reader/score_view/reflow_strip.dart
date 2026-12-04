import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/page_shape.dart';
import '../marks/pasted_music_layer.dart';
import 'page_turn_math.dart';
import 'reflow_layout.dart';

/// Reflow: the zones (systems) of every page end to end in one horizontal
/// line, all at [zoom] ([layoutReflow]). Drag to move along it, pinch to
/// zoom ([onZoom]); when the line is taller than the screen it also drags
/// up and down. The page reported ([onPageChanged]) is the one whose zone
/// is a third of the way across; a new [page] from outside (the seek bar)
/// moves to that page's first zone. A zoom or a new screen size keeps the
/// same music in place.
class ReflowStrip extends StatefulWidget {
  const ReflowStrip({
    required this.zones,
    required this.document,
    required this.paper,
    required this.zoom,
    required this.page,
    required this.enabled,
    required this.onPageChanged,
    required this.onZoom,
    super.key,
  });

  final List<ReflowZone> zones;
  final PdfDocument document;
  final Color paper;
  final double zoom;

  /// 0-based page to show.
  final int page;

  /// False while marking up or a card is open: the strip stays still.
  final bool enabled;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<double> onZoom;

  @override
  State<ReflowStrip> createState() => ReflowStripState();
}

class ReflowStripState extends State<ReflowStrip> {
  final _scroll = ScrollController();

  /// Space before the first zone and after the last.
  static const _pad = 24.0;

  late int _reported = widget.page;
  ReflowLayout? _layout;
  ({double zoom, double side, List<ReflowZone> zones})? _built;

  /// The music at [_anchorX] on screen, kept there across a new layout.
  ({int index, double t})? _anchor;
  double _anchorX = 0;

  /// Fingers on the strip, and the pinch under way.
  final _pointers = <int, Offset>{};
  ({double distance, double zoom})? _pinch;

  /// A finger is on the strip: automatic scrolling waits.
  bool get held => _pointers.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients && _layout != null) {
        _scroll.jumpTo(_clamp(_layout!.xOfPage(widget.page)));
      }
    });
  }

  @override
  void didUpdateWidget(ReflowStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.page != _reported && _scroll.hasClients && _layout != null) {
      _reported = widget.page;
      _scroll.animateTo(
        _clamp(_layout!.xOfPage(widget.page)),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double _clamp(double offset) =>
      offset.clamp(0.0, _scroll.position.maxScrollExtent);

  /// Page mode: half a screen on ([dir] 1) or back (-1). False at the end,
  /// where the turn goes past it.
  bool step(int dir) {
    if (!_scroll.hasClients) return true;
    final p = _scroll.position;
    final target = reflowTurnTarget(
      offset: p.pixels,
      viewport: p.viewportDimension,
      max: p.maxScrollExtent,
      dir: dir,
    );
    if (target == null) return false;
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
    return true;
  }

  /// Automatic scrolling: on by [fraction] of the screen width, unless a
  /// finger holds the strip. False once the end is reached.
  bool scrollBy(double fraction) {
    if (!_scroll.hasClients) return true;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 1) return false;
    if (held) return true;
    _scroll.jumpTo(
      (p.pixels + p.viewportDimension * fraction).clamp(0, p.maxScrollExtent),
    );
    return true;
  }

  void _relayout(double side) {
    final b = _built;
    if (b != null &&
        b.zoom == widget.zoom &&
        b.side == side &&
        listEquals(b.zones, widget.zones)) {
      return;
    }
    final had = _layout != null;
    _built = (zoom: widget.zoom, side: side, zones: widget.zones);
    _layout = layoutReflow(
      zones: widget.zones,
      zoom: widget.zoom,
      shortSide: side,
      aspectOf: (p) => pageAspect(widget.document, p),
    );
    final anchor = _anchor;
    if (!had || anchor == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_clamp(_layout!.xOf(anchor) + _pad - _anchorX));
    });
  }

  bool _onScroll(ScrollMetrics m) {
    final l = _layout;
    if (l == null || l.isEmpty) return false;
    final third = m.viewportDimension / 3;
    if (_pinch == null) {
      _anchorX = third;
      _anchor = l.anchorAt(m.pixels - _pad + third);
    }
    final p = l.zones[l.indexAt(m.pixels - _pad + third)].page;
    if (p != _reported) {
      _reported = p;
      widget.onPageChanged(p);
    }
    return false;
  }

  void _down(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length != 2 || !_scroll.hasClients || _layout == null) {
      return;
    }
    final [a, b] = _pointers.values.toList();
    final focal = (a.dx + b.dx) / 2;
    setState(() {
      _pinch = (distance: (a - b).distance, zoom: widget.zoom);
      _anchorX = focal;
      _anchor = _layout!.anchorAt(_scroll.position.pixels - _pad + focal);
    });
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    final pinch = _pinch;
    if (pinch == null || _pointers.length != 2 || pinch.distance < 1) return;
    final [a, b] = _pointers.values.toList();
    final zoom = (pinch.zoom * (a - b).distance / pinch.distance).clamp(
      1.0,
      3.0,
    );
    if ((zoom - widget.zoom).abs() > 0.01) widget.onZoom(zoom);
  }

  void _up(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pinch != null && _pointers.length < 2) setState(() => _pinch = null);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    _relayout(media.size.shortestSide);
    final l = _layout!;
    return Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: ColoredBox(
        color: widget.paper,
        child: LayoutBuilder(
          builder: (context, box) {
            final strip = SizedBox(height: l.band, child: _line(l));
            if (l.band <= box.maxHeight) return Center(child: strip);
            // Taller than the screen: it moves up and down too, and can be
            // brought out from under the bars.
            return SingleChildScrollView(
              physics: widget.enabled
                  ? null
                  : const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.only(top: 56 + media.padding.top, bottom: 80),
              child: strip,
            );
          },
        ),
      ),
    );
  }

  Widget _line(ReflowLayout l) {
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) => n.depth == 0 && _onScroll(n.metrics),
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        physics: widget.enabled && _pinch == null
            ? null
            : const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: _pad),
        itemCount: l.zones.length,
        itemExtentBuilder: (i, _) =>
            i < l.extents.length ? math.max(l.extents[i], 1) : null,
        itemBuilder: (_, i) {
          final z = l.zones[i];
          return Align(
            alignment: Alignment.centerLeft,
            child: SizedBox.fromSize(
              size: l.sizes[i],
              child: MusicClip(
                document: widget.document,
                page: z.page,
                rect: z.rect,
                pageSize: l.pageSizes[i],
                paper: widget.paper,
                outlined: false,
              ),
            ),
          );
        },
      ),
    );
  }
}
