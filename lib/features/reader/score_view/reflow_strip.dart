import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../marks/pasted_music_layer.dart';
import 'page_turn_math.dart';
import 'reflow_layout.dart';

/// Reflow: the zones (systems) of every page end to end in one horizontal
/// line, all at [zoom] ([layoutReflow]). Drag to move along it, pinch to
/// zoom ([onZoom]); when the line is taller than the screen it also drags
/// up and down. The page reported ([onPageChanged]) is the one whose zone
/// is a third of the way across, or the last one at the strip's end; a new
/// [page] from outside (the seek bar) moves to that page's first zone. A
/// zoom or a new screen size keeps the same music in place.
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
    this.jumped = false,
    this.fromEnd = false,
    this.finding = false,
    super.key,
  });

  final List<ReflowZone> zones;
  final PdfDocument document;
  final Color paper;
  final double zoom;

  /// 0-based page to show.
  final int page;

  /// [page] was jumped to ([ScoreView.jumped]): the strip goes straight
  /// there instead of running past the music in between.
  final bool jumped;

  /// Opened at its very end, not at [page]'s start: turned back into
  /// this setlist piece from the next.
  final bool fromEnd;

  /// Systems are still being found ([ScoreMarks.detectZones]): a Reading
  /// gap ends the strip, and turns and scrolling wait there instead of
  /// going past the end.
  final bool finding;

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

  /// The page last reported or gone to. Set in [initState]: read first in
  /// [didUpdateWidget], it would already be the new page.
  late int _reported;

  /// The page last gone to from outside, until the strip is moved another
  /// way: at its end several short pages can show, and this is the one read.
  int? _asked;
  ReflowLayout? _layout;
  ({double zoom, double side, List<ReflowZone> zones})? _built;

  /// The music at [_anchorX] on screen, kept there across a new layout.
  ({int index, double t})? _anchor;
  double _anchorX = 0;

  /// Fingers on the strip, and the pinch under way.
  final _pointers = <int, Offset>{};
  ({double distance, double zoom})? _pinch;

  /// While a pinch moves, the strip is only enlarged where it is, about
  /// [_focal]: nothing is laid out or built again until the fingers lift,
  /// when the new zoom ([_pinchZoom]) is laid out once ([ReflowStrip.onZoom]).
  final _pinchScale = ValueNotifier<double>(1);
  Offset _focal = Offset.zero;
  double? _pinchZoom;

  /// A finger is on the strip: automatic scrolling waits.
  bool get held => _pointers.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _reported = _asked = widget.page;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients && _layout != null) {
        final p = _scroll.position;
        _scroll.jumpTo(
          widget.fromEnd
              ? p.maxScrollExtent
              : _clamp(_layout!.xOfPage(widget.page)),
        );
      }
    });
  }

  @override
  void didUpdateWidget(ReflowStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.page != _reported && _scroll.hasClients && _layout != null) {
      _reported = _asked = widget.page;
      _target = null;
      if (widget.jumped) {
        // After layout, so its scroll notification can update the reader.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scroll.hasClients) return;
          _scroll.jumpTo(_clamp(_layout!.xOfPage(widget.page)));
        });
        return;
      }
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
    _pinchScale.dispose();
    super.dispose();
  }

  /// Where a turn's glide is heading, until it lands or something else
  /// moves the strip: a turn before then goes on from there.
  double? _target;

  double _clamp(double offset) =>
      offset.clamp(0.0, _scroll.position.maxScrollExtent);

  /// A drag, or the fling after it, is moving the strip.
  bool get dragged =>
      held ||
      (_target == null &&
          _scroll.hasClients &&
          _scroll.position.isScrollingNotifier.value);

  /// A turn: half a screen on ([dir] 1) or back (-1). False at the end,
  /// where the turn goes past it.
  bool step(int dir) => _turn(dir, .5) != null;

  /// Auto-scroll's stepped moves: [fraction] of a screen on. The share of
  /// a screen it moved, or null at the end.
  double? move(double fraction) => _turn(1, fraction);

  /// [fraction] of a screen in direction [dir]: the share it went, none
  /// while more music is being found, or null past the end.
  double? _turn(int dir, double fraction) {
    if (!_scroll.hasClients) return 0;
    final p = _scroll.position;
    final target = reflowTurnTarget(
      offset: _target ?? p.pixels,
      viewport: p.viewportDimension,
      max: p.maxScrollExtent,
      dir: dir,
      fraction: fraction,
    );
    // At the end while more music is being found: it waits there.
    if (target == null) return widget.finding ? 0 : null;
    final share = (target - (_target ?? p.pixels)).abs() / p.viewportDimension;
    _asked = null;
    _target = target;
    unawaited(
      _scroll
          .animateTo(
            target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          )
          // Landed, or something else took over; a later turn has its own.
          .whenComplete(() {
            if (_target == target) _target = null;
          }),
    );
    return share;
  }

  /// Automatic scrolling: on by [fraction] of the screen width, unless a
  /// finger or a turn moves the strip otherwise. False once the end (or
  /// going back, the start) is reached.
  bool scrollBy(double fraction) {
    if (!_scroll.hasClients) return true;
    final p = _scroll.position;
    if (fraction < 0) {
      if (p.pixels <= 1) return false;
    } else if (p.pixels >= p.maxScrollExtent - 1) {
      return widget.finding;
    }
    if (held || p.isScrollingNotifier.value) return true;
    _asked = null;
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
    final old = _layout;
    _built = (zoom: widget.zoom, side: side, zones: widget.zones);
    _layout = layoutReflow(
      zones: widget.zones,
      zoom: widget.zoom,
      shortSide: side,
      aspectOf: (p) => pageAspect(widget.document, p),
    );
    if (old == null) return;
    // New zones (systems found on more pages, some before this music):
    // the anchor follows its zone to where it is in the new list.
    var anchor = _anchor;
    if (anchor != null && !listEquals(old.zones, widget.zones)) {
      final i = anchor.index < old.zones.length
          ? widget.zones.indexOf(old.zones[anchor.index])
          : -1;
      anchor = i < 0 ? null : (index: i, t: anchor.t);
      _anchor = anchor;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      // Not moved yet, or its zone is gone: the page being read.
      _scroll.jumpTo(
        _clamp(
          anchor == null
              ? _layout!.xOfPage(_reported)
              : _layout!.xOf(anchor) + _pad - _anchorX,
        ),
      );
    });
  }

  /// Straight to the start of [page].
  void showPage(int page) {
    if (!_scroll.hasClients || _layout == null) return;
    _asked = page;
    _scroll.jumpTo(_clamp(_layout!.xOfPage(page)));
  }

  bool _onScroll(ScrollMetrics m) {
    final l = _layout;
    if (l == null || l.isEmpty) return false;
    final third = m.viewportDimension / 3;
    if (_pinch == null) {
      _anchorX = third;
      _anchor = l.anchorAt(m.pixels - _pad + third);
    }
    var p = l.zones[l.indexAt(m.pixels - _pad + third)].page;
    // A short last page never gets a third of the way across.
    if (!widget.finding && m.pixels >= m.maxScrollExtent - 1) {
      final last = l.zones.last.page;
      final asked = _asked;
      p = asked != null && asked >= p && asked <= last ? asked : last;
    }
    if (p != _reported) {
      _reported = p;
      widget.onPageChanged(p);
    }
    return false;
  }

  void _down(PointerDownEvent e) {
    _target = null;
    _asked = null;
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length != 2 || !_scroll.hasClients || _layout == null) {
      return;
    }
    final [a, b] = _pointers.values.toList();
    _focal = (a + b) / 2;
    setState(() {
      _pinch = (distance: (a - b).distance, zoom: widget.zoom);
      _anchorX = _focal.dx;
      _anchor = _layout!.anchorAt(_scroll.position.pixels - _pad + _focal.dx);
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
    _pinchZoom = zoom;
    _pinchScale.value = zoom / widget.zoom;
  }

  void _up(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pinch == null || _pointers.length >= 2) return;
    final zoom = _pinchZoom;
    _pinchZoom = null;
    setState(() => _pinch = null);
    _pinchScale.value = 1;
    if (zoom != null && (zoom - widget.zoom).abs() > 0.01) widget.onZoom(zoom);
  }

  @override
  Widget build(BuildContext context) {
    _relayout(MediaQuery.sizeOf(context).shortestSide);
    final top = MediaQuery.paddingOf(context).top;
    final l = _layout!;
    return Listener(
      onPointerDown: _down,
      onPointerSignal: (_) => _asked = null,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: ColoredBox(
        color: widget.paper,
        child: ValueListenableBuilder<double>(
          valueListenable: _pinchScale,
          // Always wrapped, so the strip's pages are kept as a pinch starts
          // and ends.
          builder: (context, scale, strip) => Transform(
            transform: Matrix4.identity()
              ..translateByDouble(_focal.dx, _focal.dy, 0, 1)
              ..scaleByDouble(scale, scale, 1, 1)
              ..translateByDouble(-_focal.dx, -_focal.dy, 0, 1),
            child: strip,
          ),
          child: _strip(l, top),
        ),
      ),
    );
  }

  Widget _strip(ReflowLayout l, double top) {
    return LayoutBuilder(
      builder: (context, box) {
        // Tall enough for the Reading gap before any music is found.
        final strip = SizedBox(
          height: widget.finding ? math.max(l.band, 60) : l.band,
          child: _line(l),
        );
        if (l.band <= box.maxHeight) return Center(child: strip);
        // Taller than the screen: it moves up and down too, and can be
        // brought out from under the bars.
        return SingleChildScrollView(
          physics: widget.enabled ? null : const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(top: 56 + top, bottom: 80),
          child: strip,
        );
      },
    );
  }

  /// The Reading gap at the end while systems are still being found, a
  /// page's gap after the last zone.
  static const _readingWidth = 48.0 + 200;

  Widget _reading(ReflowLayout l) => Padding(
    padding: EdgeInsetsDirectional.only(start: l.isEmpty ? 0 : 48),
    // A dark pill, to read on any paper.
    child: Center(
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: EncoreColors.ink,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: EncoreColors.amber,
              ),
            ),
            Text(
              context.l10n.reflowReading,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    ),
  );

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
        itemCount: l.zones.length + (widget.finding ? 1 : 0),
        itemExtentBuilder: (i, _) => i < l.extents.length
            ? math.max(l.extents[i], 1)
            : i == l.zones.length && widget.finding
            ? _readingWidth
            : null,
        itemBuilder: (_, i) {
          if (i == l.zones.length) return _reading(l);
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
