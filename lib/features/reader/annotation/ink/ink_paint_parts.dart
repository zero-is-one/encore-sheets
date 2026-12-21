import 'dart:math' as math;
import 'dart:ui';

import 'ink_model.dart';
import 'ink_text_metrics.dart';
import 'ink_tone.dart';

export 'ink_tone.dart';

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
/// smoothed ([smoothPath]). Arrowheads are drawn apart from the line, so
/// their tip and both wings end round like it.
Path strokePath(List<Offset> pts, InkStyle style) {
  if (!style.straight) return smoothPath(pts);
  final closed = pts.length > 2 && pts.first == pts.last;
  final (from, to) = arrowShaft(pts);
  final path = Path()..moveTo(pts[from].dx, pts[from].dy);
  for (var n = from + 1; n <= (closed ? to - 1 : to); n++) {
    final p = pts[n];
    // Going back over the line just drawn (a cross's arms): lift instead,
    // so the line keeps its round end and dashes don't run over each other.
    final back = n > from + 1 && p == pts[n - 2];
    back ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  if (closed) path.close();
  _addHeads(path, pts, from, to);
  return path;
}

/// Adds the arrowheads of [pts] outside its line [from]–[to] to [path].
/// Each wing is its own line from the tip: joined up, the turns at the tip
/// would draw spikes past it, and the one at a wing's end cut it flat.
void _addHeads(Path path, List<Offset> pts, int from, int to) {
  void wing(Offset tip, Offset end) => path
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(end.dx, end.dy);
  if (from > 0) {
    wing(pts[from], pts[from - 3]);
    wing(pts[from], pts[from - 1]);
  }
  if (to < pts.length - 1) {
    wing(pts[to], pts[to + 1]);
    wing(pts[to], pts[to + 3]);
  }
}

/// The points of a straight-edged stroke [pts] its line runs between,
/// leaving out the arrowheads at either end. A head goes out to one wing,
/// back to the tip and out to the other, each wing short beside the line.
(int from, int to) arrowShaft(List<Offset> pts) {
  final last = pts.length - 1;
  if (last < 4) return (0, last);
  double far(int a, int b) => (pts[a] - pts[b]).distance;
  // The line's length from point [a] to [b], not counting ways back.
  double line(int a, int b) {
    var sum = 0.0;
    for (var n = a + 1; n <= b; n++) {
      if (n < a + 2 || pts[n] != pts[n - 2]) sum += far(n - 1, n);
    }
    return sum;
  }

  final tail =
      pts[1] == pts[3] && line(3, last) > 2.5 * math.max(far(0, 1), far(1, 2));
  final head =
      pts[last - 3] == pts[last - 1] &&
      line(0, last - 3) >
          2.5 * math.max(far(last - 3, last - 2), far(last - 1, last));
  return (tail ? 3 : 0, head ? last - 3 : last);
}

/// Stroke [pts] (pixels) in dashes to suit a line [width] pixels wide.
/// Arrowheads stay solid, so they still read as arrowheads.
Path dashedStroke(List<Offset> pts, InkStyle style, double width) {
  if (!style.straight) return dashed(smoothPath(pts), width);
  final (from, to) = arrowShaft(pts);
  final out = dashed(strokePath(pts.sublist(from, to + 1), style), width);
  _addHeads(out, pts, from, to);
  return out;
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
