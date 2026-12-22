import 'dart:math' as math;
import 'dart:ui';

import 'ink_model.dart';
import 'ink_paint_parts.dart';
import 'ink_tilt.dart';

/// One piece of a stroke as drawn, in pixels: [path] filled, or stroked
/// [width] wide, in the stroke's color with its alpha times [alpha].
class StrokePart {
  const StrokePart(this.path, {this.alpha = 1, this.width});

  final Path path;
  final double alpha;

  /// Null: [path] is an outline, filled.
  final double? width;
}

/// Adds the segment [a]–[b] (pixels), [w] wide, to [path] as a filled
/// outline: with round ends, a pen's line, or square ones reaching half
/// its width past each point, a highlighter's. Every piece winds the same
/// way, so where they overlap they add up (the path fills non-zero): a
/// path of many segments fills as one shape, without the darker joins
/// separate translucent lines leave.
void addSegment(
  Path path,
  Offset a,
  Offset b,
  double w, {
  required bool round,
}) {
  if (w <= 0) return;
  final h = w / 2;
  if (round) {
    addDisc(path, a, h);
    if (b != a) addDisc(path, b, h);
  }
  final d = b - a;
  final len = d.distance;
  if (len == 0) {
    // A square end either side of one point: a square.
    if (!round) {
      _addQuad(
        path,
        a + Offset(-h, -h),
        a + Offset(h, -h),
        a + Offset(h, h),
        a + Offset(-h, h),
      );
    }
    return;
  }
  final u = d / len;
  final ext = round ? Offset.zero : u * h;
  final n = Offset(-u.dy, u.dx) * h;
  final s = a - ext;
  final e = b + ext;
  _addQuad(path, s - n, e - n, e + n, s + n);
}

/// Adds a disc of radius [r] around [c], wound as [addSegment]'s pieces.
void addDisc(Path path, Offset c, double r) {
  if (r <= 0) return;
  final radius = Radius.circular(r);
  path
    ..moveTo(c.dx + r, c.dy)
    ..arcToPoint(Offset(c.dx - r, c.dy), radius: radius)
    ..arcToPoint(Offset(c.dx + r, c.dy), radius: radius)
    ..close();
}

/// Four corners, clockwise on screen (y down), as the discs run.
void _addQuad(Path path, Offset p1, Offset p2, Offset p3, Offset p4) {
  path
    ..moveTo(p1.dx, p1.dy)
    ..lineTo(p2.dx, p2.dy)
    ..lineTo(p3.dx, p3.dy)
    ..lineTo(p4.dx, p4.dy)
    ..close();
}

/// Segment [n]'s (from point n-1 to point n) width in pixels, from the
/// line's own [w], and its alpha factor: [pressures] (empty for none)
/// thin it by [amount], [tilts] (empty for none) widen and lighten it.
/// The alpha is rounded to a fortieth, so a tilted stroke draws in a few
/// runs of one shade rather than a segment at a time.
({double width, double alpha}) segmentLook(
  double w,
  List<double> pressures,
  List<double> tilts,
  int n,
  double amount,
) {
  if (pressures.isNotEmpty && amount > 0) {
    final f = (pressures[n - 1] + pressures[n]) / 2;
    w *= 1 - amount + amount * f * 1.4;
  }
  var alpha = 1.0;
  if (tilts.isNotEmpty) {
    final t = (tilts[n - 1] + tilts[n]) / 2;
    w *= tiltWidthFactor(t);
    alpha = (tiltOpacityFactor(t) * 40).round() / 40;
  }
  return (width: w, alpha: alpha);
}

/// Adds segments [from] to [to] (exclusive) of [pts] (pixels) to
/// [runs]: runs of one shade, each a filled outline (see [addSegment]).
void addSegments(
  List<StrokePart> runs,
  List<Offset> pts,
  int from,
  int to, {
  required double width,
  required List<double> pressures,
  required List<double> tilts,
  required double amount,
  required bool round,
}) {
  for (var n = from; n < to; n++) {
    final look = segmentLook(width, pressures, tilts, n, amount);
    if (runs.isEmpty || runs.last.alpha != look.alpha) {
      runs.add(StrokePart(Path(), alpha: look.alpha));
    }
    addSegment(runs.last.path, pts[n - 1], pts[n], look.width, round: round);
  }
}

class _Geometry {
  _Geometry(this.size, this.k, this.amount, this.parts);

  final Size size;
  final double k;
  final double amount;
  final List<StrokePart> parts;
}

/// Each stroke's paths, for the page size it was last drawn at.
final _geometry = Expando<_Geometry>();

/// The pieces stroke [i] (two points or more, not a box) draws as on a
/// page of [size], [k] pixels per point; built once and kept with the
/// item until the page size changes. One stroked path for a line of one
/// width (cut into dashes when dashed); filled outlines for one that
/// pressure or tilt vary.
List<StrokePart> strokeParts(InkItem i, Size size, double k, double amount) {
  final kept = _geometry[i];
  if (kept != null &&
      kept.size == size &&
      kept.k == k &&
      kept.amount == amount) {
    return kept.parts;
  }
  final parts = _buildParts(i, size, k, amount);
  _geometry[i] = _Geometry(size, k, amount, parts);
  return parts;
}

List<StrokePart> _buildParts(InkItem i, Size size, double k, double amount) {
  final pts = [
    for (final p in i.points) Offset(p.dx * size.width, p.dy * size.height),
  ];
  final w = i.width * k;
  if (i.style.dashed) {
    return [StrokePart(dashedStroke(pts, i.style, w), width: w)];
  }
  final highlighter = i.kind == InkKind.highlighter;
  // Tilt shades pen strokes only, not the highlighter.
  final tilt = !highlighter && i.tilts.length == pts.length;
  final pressure = i.pressures.length == pts.length && amount > 0;
  if (!pressure && !tilt) {
    return [StrokePart(strokePath(pts, i.style), width: w)];
  }
  final runs = <StrokePart>[];
  addSegments(
    runs,
    pts,
    1,
    pts.length,
    width: w,
    pressures: pressure ? i.pressures : const [],
    tilts: tilt ? i.tilts : const [],
    amount: amount,
    round: !highlighter,
  );
  return runs;
}

/// Whether the line through [pts] passes through [box], also where it
/// crosses it between two points far apart.
bool lineMeets(Rect box, List<Offset> pts) {
  if (pts.any(box.contains)) return true;
  for (var n = 1; n < pts.length; n++) {
    if (_segmentMeets(box, pts[n - 1], pts[n])) return true;
  }
  return false;
}

/// Whether [a]–[b] passes through [box]: what's left of it after cutting
/// off the parts beyond each side.
bool _segmentMeets(Rect box, Offset a, Offset b) {
  final d = b - a;
  var from = 0.0;
  var to = 1.0;
  for (final (step, room) in [
    (-d.dx, a.dx - box.left),
    (d.dx, box.right - a.dx),
    (-d.dy, a.dy - box.top),
    (d.dy, box.bottom - a.dy),
  ]) {
    if (step == 0) {
      if (room < 0) return false;
      continue;
    }
    final t = room / step;
    step < 0 ? from = math.max(from, t) : to = math.min(to, t);
    if (from > to) return false;
  }
  return true;
}
