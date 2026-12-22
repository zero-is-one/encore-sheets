import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../stamps/stamps.dart' show StampImages;
import '../stylus/pen_hover.dart';
import 'ink_model.dart';
import 'ink_painter.dart';
import 'ink_tone.dart';

/// Follows a pen held just above one page, or a mouse over it, and keeps
/// the [mark] to show there. Fingers never count. An Apple Pencil hovers as
/// a mouse (Flutter reports it so) and touches as a stylus.
class InkHover {
  InkHover(this.markAt) {
    PenHover.shared.addListener(_penLeft);
  }

  /// What a press would place where the event is, or null for nothing.
  final HoverMark? Function(PointerEvent e) markAt;

  /// The mark showing; its layer alone repaints as it changes.
  final mark = ValueNotifier<HoverMark?>(null);

  /// The mark stands in for the mouse pointer. Still so while a mouse
  /// draws, so the pointer doesn't blink in and out with each stroke.
  final hidesPointer = ValueNotifier<bool>(false);

  /// Where the pen or mouse hovers, while it does.
  PointerEvent? _over;

  /// The mice and pens on the page itself, not on something over it.
  final _inside = <int>{};

  bool _following = false;
  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _drop();
    PenHover.shared.removeListener(_penLeft);
    mark.dispose();
    hidesPointer.dispose();
  }

  /// A pointer hovers over the page at [e].
  void over(PointerEvent e) {
    // Flutter makes up a hover to where a pen comes down, also for pens the
    // screen can't sense before that.
    if (e.synthesized || e.kind == PointerDeviceKind.touch) return;
    if (_over == null) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_anywhere);
    }
    _over = e;
    _refresh();
    _follow();
  }

  /// A pointer came down on the page, and the page has taken it.
  void pressed(PointerDownEvent e) {
    // A resting palm leaves the mark be, unless the page drew with it.
    if (e.kind == PointerDeviceKind.touch) return _refresh();
    _drop();
    mark.value = null;
  }

  /// A pointer lifted from the page, or its touch was cancelled.
  void lifted(PointerEvent e) {
    if (e.kind == PointerDeviceKind.touch) return _refresh();
    // A mouse hovers on; a pen only if the screen goes on to say so.
    if (e.kind == PointerDeviceKind.mouse && _inside.contains(e.device)) {
      over(e);
    } else {
      leave();
    }
  }

  void entered(PointerEvent e) => _inside.add(e.device);

  void exited(PointerEvent e) {
    _inside.remove(e.device);
    if (_over == null || _over!.device == e.device) leave();
  }

  /// Nothing hovers over the page any more.
  void leave() {
    _drop();
    _refresh();
  }

  void _drop() {
    if (_over == null) return;
    _over = null;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_anywhere);
  }

  void _penLeft() {
    final kind = _over?.kind;
    if (kind == PointerDeviceKind.stylus ||
        kind == PointerDeviceKind.invertedStylus) {
      leave();
    }
  }

  /// Every pointer event in the app, after the page has had its own: one
  /// the page didn't get is over something else. (A [MouseRegion] isn't
  /// told about a pen's eraser end.)
  void _anywhere(PointerEvent e) {
    final over = _over;
    if (over == null || e.device != over.device) return;
    if (e is PointerRemovedEvent ||
        (e is PointerHoverEvent &&
            !identical(e.original ?? e, over.original ?? over))) {
      leave();
    }
  }

  void _refresh() {
    final over = _over;
    mark.value = over == null ? null : markAt(over);
    hidesPointer.value = mark.value != null;
  }

  /// While hovering, works the mark out again after each frame drawn: the
  /// page may have moved or zoomed under a still pen, or the tool changed.
  void _follow() {
    if (_following) return;
    _following = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _following = false;
      if (_disposed || _over == null) return;
      _refresh();
      _follow();
    });
  }
}

/// Where a press would land, drawn at [at] (page fractions). [px] is one
/// pixel on the screen, in the page's own.
@immutable
sealed class HoverMark {
  const HoverMark(this.at, this.px);

  final Offset at;
  final double px;

  /// All that it's drawn from: equal marks look the same.
  Object get _key;

  void paint(Canvas canvas, Size size);

  /// Outlines [shape], dark edged with white so it shows on any paper and
  /// over the music.
  void _outline(Canvas canvas, Path shape) {
    final line = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawPath(
        shape,
        line
          ..color = EncoreColors.hoverLight
          ..strokeWidth = 3 * px,
      )
      ..drawPath(
        shape,
        line
          ..color = EncoreColors.hoverDark
          ..strokeWidth = px,
      );
  }

  @override
  bool operator ==(Object other) => other is HoverMark && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

/// A pen: a dot as big as its line, cut square for flat ends, in a thin
/// outline that keeps a fine or pale one easy to find.
class PenMark extends HoverMark {
  const PenMark(
    super.at,
    super.px, {
    required this.color,
    required this.width,
    required this.flat,
    this.tone,
  });

  /// The pen's own, its opacity included.
  final Color color;

  /// In points on a page 800 wide.
  final double width;
  final bool flat;

  /// The paper's, for the dot to look as the ink will.
  final InkTone? tone;

  /// The outline's least distance from the middle, on the screen.
  static const _least = 5.0;

  @override
  Object get _key => (at, px, color, width, flat, tone);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(at.dx * size.width, at.dy * size.height);
    final r = width * size.width / 800 / 2;
    Path shape(double r) {
      final box = Rect.fromCircle(center: c, radius: r);
      return flat ? (Path()..addRect(box)) : (Path()..addOval(box));
    }

    canvas.drawPath(
      shape(r),
      Paint()
        // As the ink (see `strokeColor` and `inkPaint`).
        ..color = (flat ? tone?.highlight(color) : tone?.mark(color)) ?? color
        ..blendMode = flat ? InkTone.under(tone) : BlendMode.srcOver,
    );
    _outline(canvas, shape(math.max(r + 1.5 * px, _least * px)));
  }
}

/// The eraser: a ring around what it reaches, [reach] in page fractions
/// both ways (as `inkTouches` measures), so taller than wide on most pages.
class EraserMark extends HoverMark {
  const EraserMark(super.at, super.px, this.reach);

  final double reach;

  @override
  Object get _key => (at, px, reach);

  @override
  void paint(Canvas canvas, Size size) => _outline(
    canvas,
    Path()..addOval(
      Rect.fromCenter(
        center: Offset(at.dx * size.width, at.dy * size.height),
        width: reach * 2 * size.width,
        height: reach * 2 * size.height,
      ),
    ),
  );
}

/// A stamp: a faint copy of [ink], the stamp as it would be placed. One
/// that hardly shows on the paper (white on white paper) is outlined.
class StampMark extends HoverMark {
  const StampMark(
    super.at,
    super.px,
    this.ink, {
    required this.look,
    this.tone,
  });

  final List<InkItem> ink;

  /// What [ink] was made from, [at] aside.
  final Object look;

  /// The paper's.
  final InkTone? tone;

  static const _faint = 0.55;

  @override
  Object get _key => (at, px, look, tone);

  bool _shows(InkItem i) {
    final paper = tone?.call(Colors.white) ?? Colors.white;
    final ink = strokeColor(i, tone);
    final c = Color.alphaBlend(ink.withValues(alpha: ink.a * _faint), paper);
    final (a, b) = (c.computeLuminance(), paper.computeLuminance());
    return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05) > 1.4;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (ink.isEmpty) return;
    for (final i in ink) {
      paintItem(
        canvas,
        size,
        i.withOpacity(i.opacity * _faint),
        size.width / 800,
        0,
        tone: tone,
      );
    }
    if (ink.any(_shows)) return;
    final b = ink
        .map((i) => i.boundsOn(size.aspectRatio))
        .reduce((a, b) => a.expandToInclude(b));
    _outline(
      canvas,
      Path()..addRect(
        Rect.fromLTRB(
          b.left * size.width,
          b.top * size.height,
          b.right * size.width,
          b.bottom * size.height,
        ).inflate(2 * px),
      ),
    );
  }
}

/// Draws the mark in a layer of its own, so moving it repaints no ink.
class HoverLayer extends StatelessWidget {
  const HoverLayer(this.mark, {super.key});

  final ValueNotifier<HoverMark?> mark;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: HoverPainter(mark)),
    ),
  );
}

class HoverPainter extends CustomPainter {
  HoverPainter(this.mark)
    // A picture stamp appears once it has decoded.
    : super(repaint: Listenable.merge([mark, StampImages.shared]));

  final ValueNotifier<HoverMark?> mark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    mark.value?.paint(canvas, size);
  }

  @override
  bool shouldRepaint(HoverPainter old) => old.mark != mark;
}

/// The page's area for [hover]: hides the mouse pointer while the mark
/// shows, and notices pens and mice leaving, also when something opens
/// over the page under a still one.
class HoverRegion extends StatelessWidget {
  const HoverRegion({required this.hover, required this.child, super.key});

  final InkHover hover;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: hover.hidesPointer,
    builder: (context, hides, child) => MouseRegion(
      cursor: hides ? SystemMouseCursors.none : MouseCursor.defer,
      onEnter: hover.entered,
      onExit: hover.exited,
      child: child,
    ),
    child: child,
  );
}
