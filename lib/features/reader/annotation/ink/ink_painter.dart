import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:material_ui/material_ui.dart';

import '../../settings/general_settings.dart';
import '../annotation_session.dart';
import '../stamps/stamp_paint.dart';
import '../stamps/stamps.dart' show StampImages;

import 'ink_model.dart';
import 'ink_paint_parts.dart';
import 'ink_tilt.dart';

/// Draws the ink of one page on its visible layers, plus [extra] (the
/// stroke being drawn) and a box around the items [session] has selected.
/// The note being typed is left out: its editor draws it.
class InkLayer extends StatelessWidget {
  const InkLayer({
    required this.ink,
    required this.page,
    this.extra,
    this.session,
    this.tone,
    super.key,
  });

  final ScoreInk ink;
  final int page;
  final InkItem? extra;

  /// While marking up: its ink selection is boxed.
  final AnnotationSession? session;

  /// Text colors for the paper (see [InkTone]).
  final InkTone? tone;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // Its own layer: the stamp being aimed or the stroke being drawn
    // repaints every frame without redrawing all the page's ink.
    child: RepaintBoundary(
      child: ListenableBuilder(
        listenable: Listenable.merge([ink, ?session]),
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: InkPainter(
            items: [
              for (final i in ink.on(page))
                if (layerVisible(i.layer) &&
                    !identical(i, session?.textEdit?.original))
                  i,
            ],
            extra: extra,
            tone: tone,
            selected: session?.inkPage == page
                ? session!.inkSelection
                : const {},
            amount: GeneralSettings.shared.variableWidth.amount,
          ),
        ),
      ),
    ),
  );
}

/// Whether the layer with id [id] is shown (ink on a deleted layer isn't).
bool layerVisible(int id) =>
    AnnotationSession.layers.where((l) => l.id == id).firstOrNull?.visible ??
    false;

class InkPainter extends CustomPainter {
  InkPainter({
    required this.items,
    this.extra,
    this.selected = const {},
    this.amount = 0.6,
    this.tone,
    this.outlined = false,
    // Image stamps appear once their picture has decoded.
  }) : super(repaint: StampImages.shared);

  final List<InkItem> items;
  final InkItem? extra;

  /// Indexes into [items] drawn with a selection box.
  final Set<int> selected;

  /// How much pressure thins a stroke (Settings › Variable width).
  final double amount;

  /// Text colors for the paper (see [InkTone]).
  final InkTone? tone;

  /// Text without a border gets a thin outline, so a note being moved
  /// shows how far it reaches.
  final bool outlined;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 800;
    for (final (n, i) in items.indexed) {
      paintItem(canvas, size, i, k, amount, tone: tone);
      if (outlined && i.kind == InkKind.text && !i.style.border) {
        _outline(canvas, size, i.boundsOn(size.width / size.height));
      }
      if (selected.contains(n)) {
        _box(canvas, size, i.boundsOn(size.width / size.height));
      }
    }
    if (extra case final e?) paintItem(canvas, size, e, k, amount, tone: tone);
  }

  void _outline(Canvas canvas, Size size, Rect r) => canvas.drawRect(
    Rect.fromLTRB(
      r.left * size.width,
      r.top * size.height,
      r.right * size.width,
      r.bottom * size.height,
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99F5B841),
  );

  void _box(Canvas canvas, Size size, Rect r) {
    final rect = Rect.fromLTRB(
      r.left * size.width,
      r.top * size.height,
      r.right * size.width,
      r.bottom * size.height,
    ).inflate(4);
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFF5B841),
    );
  }

  @override
  bool shouldRepaint(InkPainter old) =>
      // Rebuilt with the same ink (a tool change, say): no need to repaint.
      !listEquals(old.items, items) ||
      old.extra != extra ||
      !setEquals(old.selected, selected) ||
      old.amount != amount ||
      old.tone != tone ||
      old.outlined != outlined;
}

/// Paints [i] on a page of [size], [k] logical pixels per design point;
/// text in colors for the paper ([tone]).
void paintItem(
  Canvas canvas,
  Size size,
  InkItem i,
  double k,
  double amount, {
  InkTone? tone,
}) {
  Offset at(Offset f) => Offset(f.dx * size.width, f.dy * size.height);
  final color = i.color.withValues(alpha: i.color.a * i.opacity);
  switch (i.kind) {
    case InkKind.text || InkKind.stamp:
      if (i.points.isEmpty) return;
      if (i.kind == InkKind.stamp) {
        paintStamp(canvas, at(i.points.first), i.text, i.width * k, color);
        return;
      }
      paintText(canvas, at(i.points.first), i, color, k, tone: tone);
    case InkKind.pen || InkKind.highlighter:
      final highlighter = i.kind == InkKind.highlighter;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = highlighter ? StrokeCap.square : StrokeCap.round
        // Shapes keep sharp corners; hand-drawn ink rounds them.
        ..strokeJoin = i.style.straight ? StrokeJoin.miter : StrokeJoin.round
        ..strokeMiterLimit = 5
        ..blendMode = highlighter ? BlendMode.multiply : BlendMode.srcOver;
      final pts = i.points;
      if (pts.isEmpty) return;
      if (i.style.box) {
        canvas.drawRect(
          Rect.fromPoints(at(pts.first), at(pts.last)),
          paint..style = PaintingStyle.fill,
        );
        return;
      }
      if (i.style.dashed && pts.length > 1) {
        final w = i.width * k;
        canvas.drawPath(
          dashed(strokePath([for (final p in pts) at(p)], i.style), w),
          paint..strokeWidth = w,
        );
        return;
      }
      // Tilt shades pen strokes only, not the highlighter.
      final tilt = !highlighter && i.tilts.length == pts.length;
      if (pts.length == 1) {
        final t = tilt ? i.tilts.first : 0.0;
        canvas.drawCircle(
          at(pts.first),
          i.width * k / 2 * tiltWidthFactor(t),
          paint
            ..style = PaintingStyle.fill
            ..color = color.withValues(alpha: color.a * tiltOpacityFactor(t)),
        );
        return;
      }
      final pressure = i.pressures.length == pts.length && amount > 0;
      if (!pressure && !tilt) {
        canvas.drawPath(
          strokePath([for (final p in pts) at(p)], i.style),
          paint..strokeWidth = i.width * k,
        );
        return;
      }
      // Variable width: one segment at a time.
      for (var n = 1; n < pts.length; n++) {
        var w = i.width * k;
        if (pressure) {
          final f = (i.pressures[n - 1] + i.pressures[n]) / 2;
          w *= 1 - amount + amount * f * 1.4;
        }
        if (tilt) {
          final t = (i.tilts[n - 1] + i.tilts[n]) / 2;
          w *= tiltWidthFactor(t);
          paint.color = color.withValues(alpha: color.a * tiltOpacityFactor(t));
        }
        paint.strokeWidth = w;
        canvas.drawLine(at(pts[n - 1]), at(pts[n]), paint);
      }
  }
}
