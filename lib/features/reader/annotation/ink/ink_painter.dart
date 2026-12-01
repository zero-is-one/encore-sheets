import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_theme.dart';
import '../../settings/general_settings.dart';
import '../annotation_session.dart';
import '../stamps/stamp_paint.dart';
import '../stamps/stamps.dart';
import 'ink_model.dart';
import 'ink_tilt.dart';

/// Draws the ink of one page on its visible layers, plus [extra] (the
/// stroke being drawn) and a box around the items [session] has selected.
class InkLayer extends StatelessWidget {
  const InkLayer({
    required this.ink,
    required this.page,
    this.extra,
    this.session,
    super.key,
  });

  final ScoreInk ink;
  final int page;
  final InkItem? extra;

  /// While marking up: its ink selection is boxed.
  final AnnotationSession? session;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ListenableBuilder(
      listenable: Listenable.merge([ink, ?session]),
      builder: (context, _) => CustomPaint(
        size: Size.infinite,
        painter: InkPainter(
          items: [
            for (final i in ink.on(page))
              if (layerVisible(i.layer)) i,
          ],
          extra: extra,
          selected: session?.inkPage == page ? session!.inkSelection : const {},
          amount: GeneralSettings.shared.variableWidth.amount,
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
  });

  final List<InkItem> items;
  final InkItem? extra;

  /// Indexes into [items] drawn with a selection box.
  final Set<int> selected;

  /// How much pressure thins a stroke (Settings › Variable width).
  final double amount;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 800;
    for (final (n, i) in items.indexed) {
      paintItem(canvas, size, i, k, amount);
      if (selected.contains(n)) _box(canvas, size, i.bounds);
    }
    if (extra case final e?) paintItem(canvas, size, e, k, amount);
  }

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
      old.items != items ||
      old.extra != extra ||
      old.selected != selected ||
      old.amount != amount;
}

/// Paints [i] on a page of [size], [k] logical pixels per design point.
void paintItem(Canvas canvas, Size size, InkItem i, double k, double amount) {
  Offset at(Offset f) => Offset(f.dx * size.width, f.dy * size.height);
  final color = i.color.withValues(alpha: i.color.a * i.opacity);
  switch (i.kind) {
    case InkKind.text || InkKind.stamp:
      if (i.points.isEmpty) return;
      // A Bravura stamp is centred on its point.
      final g = i.kind == InkKind.stamp ? stampGlyph(i.text) : null;
      if (g != null) {
        paintGlyph(canvas, at(i.points.first), g, i.width * k, color);
        return;
      }
      final tp = TextPainter(
        text: TextSpan(
          text: i.text,
          style: i.kind == InkKind.text
              ? EncoreText.hand(size: i.width * k, color: color)
              : textStampStyle(i.width * k, color),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at(i.points.first));
    case InkKind.pen || InkKind.highlighter:
      final highlighter = i.kind == InkKind.highlighter;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = highlighter ? StrokeCap.square : StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..blendMode = highlighter ? BlendMode.multiply : BlendMode.srcOver;
      final pts = i.points;
      if (pts.isEmpty) return;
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
        final path = Path()..moveTo(at(pts.first).dx, at(pts.first).dy);
        for (var n = 1; n < pts.length; n++) {
          // Smooth through midpoints.
          final a = at(pts[n - 1]);
          final b = at(pts[n]);
          final mid = (a + b) / 2;
          path.quadraticBezierTo(a.dx, a.dy, mid.dx, mid.dy);
        }
        path.lineTo(at(pts.last).dx, at(pts.last).dy);
        canvas.drawPath(path, paint..strokeWidth = i.width * k);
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
