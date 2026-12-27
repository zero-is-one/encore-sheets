import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../settings/general_settings.dart';
import '../annotation_session.dart';
import '../layers/score_layers.dart';
import '../stamps/stamp_paint.dart';
import '../stamps/stamps.dart' show StampImages;

import 'ink_geometry.dart';
import 'ink_model.dart';
import 'ink_paint_parts.dart';
import 'ink_picture_cache.dart';
import 'ink_tilt.dart';

/// Draws the ink of one page on its visible layers, plus [extra] (the
/// stroke being drawn) and a box around the items [session] has selected.
/// The note being typed is left out: its editor draws it. The page's ink
/// is recorded once and replayed until it changes (see [InkPictureCache]).
class InkLayer extends StatefulWidget {
  const InkLayer({
    required this.ink,
    required this.page,
    this.extra,
    this.session,
    this.tone,
    this.layers,
    super.key,
  });

  final ScoreInk ink;
  final int page;
  final InkItem? extra;

  /// While marking up: its ink selection is boxed.
  final AnnotationSession? session;

  /// The ink's colors on the paper (see [InkTone]).
  final InkTone? tone;

  /// Draws just these layers (by id) instead of the visible ones.
  final Set<int>? layers;

  @override
  State<InkLayer> createState() => _InkLayerState();
}

class _InkLayerState extends State<InkLayer> {
  final _cache = InkPictureCache();
  late Listenable _changes = _listenTo();

  /// Repaints when a stamp's picture decodes or a face loads.
  static final Listenable _repaint = Listenable.merge([
    StampImages.shared,
    PaintingBinding.instance.systemFonts,
  ]);

  Listenable _listenTo() {
    final s = widget.session;
    return Listenable.merge([widget.ink, ?s, ?s?.inkPreview]);
  }

  @override
  void didUpdateWidget(InkLayer old) {
    super.didUpdateWidget(old);
    if (old.ink != widget.ink || old.session != widget.session) {
      _changes = _listenTo();
    }
  }

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // Its own layer: the stamp being aimed or the stroke being drawn
    // repaints every frame without redrawing all the page's ink.
    child: RepaintBoundary(
      child: ListenableBuilder(
        listenable: _changes,
        builder: (context, _) {
          final s = widget.session;
          final page = widget.page;
          // A selection being resized shows as it would land.
          final preview = s?.inkPreview.value;
          final all = preview != null && preview.page == page
              ? preview.items
              : widget.ink.on(page);
          final chosen = s?.inkPage == page ? s!.inkSelection : const <int>{};
          final items = <InkItem>[];
          final selected = <int>{};
          // The note being typed: its editor shows it. A copy of its page may
          // hold the same one.
          final typed = s?.textEdit?.home == page
              ? s?.textEdit?.original
              : null;
          for (final n in widget.ink.drawOrder(all, only: widget.layers)) {
            final i = all[n];
            if (identical(i, typed)) continue;
            if (chosen.contains(n)) selected.add(items.length);
            items.add(i);
          }
          return CustomPaint(
            size: Size.infinite,
            painter: InkPainter(
              items: items,
              extra: widget.extra,
              tone: widget.tone,
              selected: selected,
              amount: GeneralSettings.shared.variableWidth.amount,
              cache: _cache,
              repaint: _repaint,
            ),
          );
        },
      ),
    ),
  );
}

class InkPainter extends CustomPainter {
  InkPainter({
    required this.items,
    this.extra,
    this.selected = const {},
    this.amount = 0.6,
    this.tone,
    this.outlined = false,
    this.cache,
    // Image stamps appear once their picture has decoded.
    Listenable? repaint,
  }) : super(repaint: repaint ?? StampImages.shared);

  final List<InkItem> items;
  final InkItem? extra;

  /// Indexes into [items] drawn with a selection box.
  final Set<int> selected;

  /// How much pressure thins a stroke (Settings › Variable width).
  final double amount;

  /// The ink's colors on the paper (see [InkTone]).
  final InkTone? tone;

  /// Text without a border gets a thin outline, so a note being moved
  /// shows how far it reaches.
  final bool outlined;

  /// Where [items] are kept recorded between paints; without one they're
  /// drawn afresh each time.
  final InkPictureCache? cache;

  @override
  void paint(Canvas canvas, Size size) {
    final c = cache;
    if (c == null) {
      _paintItems(canvas, size);
    } else {
      canvas.drawPicture(
        c.pictureOf(
          items: items,
          selected: selected,
          size: size,
          amount: amount,
          tone: tone,
          outlined: outlined,
          record: (canvas) => _paintItems(canvas, size),
        ),
      );
    }
    final k = size.width / 800;
    if (extra case final e?) paintItem(canvas, size, e, k, amount, tone: tone);
  }

  /// [items] in order, then their outlines and selection boxes on top.
  /// Highlighters one after another share a layer that blends with the
  /// page as one, each drawn into it plainly.
  void _paintItems(Canvas canvas, Size size) {
    final k = size.width / 800;
    var n = 0;
    while (n < items.length) {
      final mark = items[n];
      // A single draw can blend directly. Overlapping marks and strokes
      // made of several draws must still composite as one group.
      if (mark.kind != InkKind.highlighter ||
          ((n + 1 == items.length ||
                  items[n + 1].kind != InkKind.highlighter) &&
              (mark.points.length < 2 ||
                  mark.style.box ||
                  strokeParts(mark, size, k, amount).length == 1))) {
        paintItem(canvas, size, items[n++], k, amount, tone: tone);
        continue;
      }
      // Preserve compositing order. Bound each group to its actual paths,
      // including pressure outlines, square caps and mitered joins.
      var end = n;
      Rect? bounds;
      void include(Rect r) => bounds = bounds?.expandToInclude(r) ?? r;
      while (end < items.length && items[end].kind == InkKind.highlighter) {
        final item = items[end++];
        if (item.points.isEmpty) continue;
        if (item.style.box || item.points.length == 1) {
          Offset at(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
          include(
            Rect.fromPoints(
              at(item.points.first),
              at(item.points.last),
            ).inflate(item.width * k * 2),
          );
        } else {
          for (final part in strokeParts(item, size, k, amount)) {
            include(part.path.getBounds().inflate((part.width ?? 0) * 3));
          }
        }
      }
      if (bounds == null) {
        n = end;
        continue;
      }
      canvas.save();
      final area = bounds!.inflate(2);
      canvas.clipRect(area, doAntiAlias: false);
      canvas.saveLayer(area, Paint()..blendMode = InkTone.under(tone));
      while (n < end) {
        paintItem(
          canvas,
          size,
          items[n++],
          k,
          amount,
          tone: tone,
          blend: BlendMode.srcOver,
        );
      }
      canvas.restore();
      canvas.restore();
    }
    final aspect = size.width / size.height;
    for (final (n, i) in items.indexed) {
      if (outlined && i.kind == InkKind.text && !i.style.border) {
        _outline(canvas, size, i.boundsOn(aspect));
      }
      if (selected.contains(n)) _box(canvas, size, i.boundsOn(aspect));
    }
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
        ..color = EncoreColors.amber,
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
/// in its colors for the paper ([tone]). A highlighter blends with what's
/// under it unless [blend] says otherwise (see [InkPainter]).
void paintItem(
  Canvas canvas,
  Size size,
  InkItem i,
  double k,
  double amount, {
  InkTone? tone,
  BlendMode? blend,
}) {
  Offset at(Offset f) => Offset(f.dx * size.width, f.dy * size.height);
  final color = switch (i.kind) {
    // These take the tone as they're painted.
    InkKind.text ||
    InkKind.stamp => i.color.withValues(alpha: i.color.a * i.opacity),
    _ => strokeColor(i, tone),
  };
  switch (i.kind) {
    case InkKind.text || InkKind.stamp:
      if (i.points.isEmpty) return;
      if (i.kind == InkKind.stamp) {
        paintStamp(
          canvas,
          at(i.points.first),
          i.text,
          i.width * k,
          color,
          tone: tone,
        );
        return;
      }
      paintText(canvas, at(i.points.first), i, color, k, tone: tone);
    case InkKind.pen || InkKind.highlighter:
      final highlighter = i.kind == InkKind.highlighter;
      final paint = inkPaint(i, color, tone: tone, blend: blend);
      final pts = i.points;
      if (pts.isEmpty) return;
      if (i.style.box) {
        canvas.drawRect(
          Rect.fromPoints(at(pts.first), at(pts.last)),
          paint..style = PaintingStyle.fill,
        );
        return;
      }
      if (pts.length == 1) {
        // Tilt shades pen strokes only, not the highlighter.
        final tilt = !highlighter && i.tilts.length == 1;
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
      if (i.isFilledShape) {
        // See-through like a highlighter, so the notes inside stay readable.
        canvas.drawPath(
          strokePath([for (final p in pts) at(p)], i.style),
          Paint()
            ..color = tone?.highlight(i.style.fill!) ?? i.style.fill!
            ..blendMode = blend ?? InkTone.under(tone),
        );
        if (color.a == 0) return;
      }
      paintParts(canvas, strokeParts(i, size, k, amount), paint, color);
  }
}

/// The color stroke [i] draws in on the paper ([tone]), its opacity
/// included.
Color strokeColor(InkItem i, InkTone? tone) {
  final c = i.color.withValues(alpha: i.color.a * i.opacity);
  if (tone == null) return c;
  return i.kind == InkKind.highlighter ? tone.highlight(c) : tone.mark(c);
}

/// The paint stroke [i] draws with, in [color]: round ends and joins for
/// a pen (sharp corners for shapes), square ends for a highlighter, which
/// lies under the music ([InkTone.under]) unless [blend] says otherwise.
Paint inkPaint(InkItem i, Color color, {InkTone? tone, BlendMode? blend}) {
  final highlighter = i.kind == InkKind.highlighter;
  return Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = highlighter ? StrokeCap.square : StrokeCap.round
    // Shapes keep sharp corners; hand-drawn ink rounds them.
    ..strokeJoin = i.style.straight ? StrokeJoin.miter : StrokeJoin.round
    ..strokeMiterLimit = 5
    ..blendMode =
        blend ?? (highlighter ? InkTone.under(tone) : BlendMode.srcOver);
}

/// Draws [parts] with [paint], each in [color] times its alpha.
void paintParts(
  Canvas canvas,
  List<StrokePart> parts,
  Paint paint,
  Color color,
) {
  for (final p in parts) {
    paint.color = color.withValues(alpha: color.a * p.alpha);
    if (p.width case final w?) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = w;
    } else {
      paint.style = PaintingStyle.fill;
    }
    canvas.drawPath(p.path, paint);
  }
}
