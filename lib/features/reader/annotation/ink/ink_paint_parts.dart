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

/// A path through [pts] (pixels) for [style]: straight from point to point
/// when its corners stay sharp (closed when it ends where it began), else
/// smoothed ([smoothPath]).
Path strokePath(List<Offset> pts, InkStyle style) {
  if (!style.straight) return smoothPath(pts);
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  final closed = pts.length > 2 && pts.first == pts.last;
  for (final p in pts.skip(1).take(pts.length - (closed ? 2 : 1))) {
    path.lineTo(p.dx, p.dy);
  }
  return closed ? (path..close()) : path;
}

/// [path] cut into dashes to suit a line [width] pixels wide (round caps
/// lengthen each dash by a width, so the gaps leave room for that).
Path dashed(Path path, double width) => dashedFrom(path, width).dashes;

/// [path] cut into dashes as [dashed] does, its first contour starting
/// [phase] pixels into the dash pattern (a stroke dashed a piece at a
/// time, as it's drawn); [end] is how far into the pattern it ends.
({Path dashes, double end}) dashedFrom(
  Path path,
  double width, [
  double phase = 0,
]) {
  final dash = width < 1.5 ? 4.0 : width * 2.5;
  final gap = width < 1.5 ? 3.0 : width * 2.5;
  final out = Path();
  var end = phase;
  for (final m in path.computeMetrics()) {
    var d = -phase;
    while (d < m.length) {
      final from = d < 0 ? 0.0 : d;
      if (d + dash > from) {
        out.addPath(m.extractPath(from, d + dash), Offset.zero);
      }
      d += dash + gap;
    }
    end = (phase + m.length) % (dash + gap);
    // Each further contour starts the pattern afresh.
    phase = 0;
  }
  return (dashes: out, end: end);
}

/// Maps a note's colors for the paper it's on (night paper inverts them,
/// so notes stay readable; toned paper tints them, so white doesn't glare).
typedef InkTone = Color Function(Color c);

/// Paints text item [i] with its box's top-left at [at] (pixels), in
/// [color] (its opacity applied), [k] pixels per point: its fill, then its
/// border, then the text. Without [glyphs] only the fill and border are
/// drawn (the note being typed shows its letters in the editor).
void paintText(
  Canvas canvas,
  Offset at,
  InkItem i,
  Color color,
  double k, {
  InkTone? tone,
  bool glyphs = true,
}) {
  final s = i.style;
  Color toned(Color c) => tone == null ? c : tone(c);
  Color faded(Color c) => c.withValues(alpha: c.a * i.opacity);
  // Kept laid out between paints (see `cachedInkText`): not disposed here.
  final l = cachedInkText(i.text, i.width, toned(color), s, k);
  final rect = at & l.box;
  final radius = Radius.circular(i.width * k * 0.1);
  if (s.fill case final f?) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..color = faded(toned(f)),
    );
  }
  if (s.border) {
    final w = inkBorderWidth(i) * k;
    canvas.drawRRect(
      // Inside the box, so the box is all the note covers.
      RRect.fromRectAndRadius(rect.deflate(w / 2), radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = s.borderColor == null
            ? toned(color)
            : faded(toned(s.borderColor!)),
    );
  }
  if (glyphs) l.painter.paint(canvas, at + l.textAt);
}

/// Text item [i]'s border width in points: its own, or (a note made before
/// the setting) one that follows the font size.
double inkBorderWidth(InkItem i) =>
    i.style.borderWidth ?? (i.width / 14).clamp(0.75, 8);
