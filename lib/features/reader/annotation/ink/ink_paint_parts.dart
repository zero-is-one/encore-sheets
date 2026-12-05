import 'dart:ui';

import 'ink_model.dart';
import 'ink_text_metrics.dart';

/// A path through [pts] (pixels), smoothed through the midpoints.
Path smoothPath(List<Offset> pts) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var n = 1; n < pts.length; n++) {
    final a = pts[n - 1];
    final b = pts[n];
    final mid = (a + b) / 2;
    path.quadraticBezierTo(a.dx, a.dy, mid.dx, mid.dy);
  }
  return path..lineTo(pts.last.dx, pts.last.dy);
}

/// [path] cut into dashes to suit a line [width] pixels wide (round caps
/// lengthen each dash by a width, so the gaps leave room for that).
Path dashed(Path path, double width) {
  final dash = width < 1.5 ? 4.0 : width * 2.5;
  final gap = width < 1.5 ? 3.0 : width * 2.5;
  final out = Path();
  for (final m in path.computeMetrics()) {
    var d = 0.0;
    while (d < m.length) {
      out.addPath(m.extractPath(d, d + dash), Offset.zero);
      d += dash + gap;
    }
  }
  return out;
}

/// Paints text item [i] with its top-left at [at] (pixels), in [color],
/// [k] pixels per point: its fill and border, then the text inside.
void paintText(Canvas canvas, Offset at, InkItem i, Color color, double k) {
  final s = i.style;
  final size = i.width * k;
  final tp = inkTextPainter(i.text, size, color, s, k);
  final pad = inkTextPad(size, s);
  if (s.framed) {
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(at.dx, at.dy, tp.width + pad * 2, tp.height + pad * 2),
      Radius.circular(pad / 2),
    );
    if (s.fill case final f?) {
      canvas.drawRRect(
        box,
        Paint()..color = f.withValues(alpha: f.a * i.opacity),
      );
    }
    if (s.border) {
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (size / 14).clamp(0.75, 8)
          ..color = color,
      );
    }
  }
  tp.paint(canvas, at + Offset(pad, pad));
  tp.dispose();
}
