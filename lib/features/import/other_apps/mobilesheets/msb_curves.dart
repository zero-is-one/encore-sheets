import 'msb_ink.dart';

const _penLift = 3.4028234663852886e38;

/// Freehand strokes: [flag, n, width, x, y, …] per stroke, pen lifts as
/// Float.MAX pairs. flag 1: quadratic curves through midpoints; flag 0:
/// cubic Bézier triples after the first point. Flattened to polylines.
List<({double width, List<MsPoint> points})> freehandPaths(
  List<double> p,
  double scale, {
  bool midpoints = false,
}) {
  if (p.isEmpty) return const [];
  final cubic = p.first != 1 && !midpoints;
  final out = <({double width, List<MsPoint> points})>[];
  var i = 1;
  while (i + 1 < p.length) {
    final n = p[i].round();
    final width = p[i + 1] * scale;
    final values = p.sublist(i + 2, (i + 2 + n).clamp(0, p.length));
    i += n + 2;
    if (n <= 0 || width <= 0) continue;
    var run = <MsPoint>[];
    void end() {
      if (run.isNotEmpty) {
        out.add((width: width, points: cubic ? _cubic(run) : _quad(run)));
      }
      run = [];
    }

    for (var j = 0; j + 1 < values.length; j += 2) {
      if (values[j] >= _penLift || values[j + 1] >= _penLift) {
        end();
      } else {
        run.add((x: values[j] * scale, y: values[j + 1] * scale));
      }
    }
    end();
  }
  return out;
}

/// Quadratic curves with each point as control, ending midway to the next,
/// then a straight line to the last point.
List<MsPoint> _quad(List<MsPoint> pts) {
  if (pts.length < 3) return pts;
  final out = <MsPoint>[pts.first];
  var from = pts.first;
  for (var k = 1; k < pts.length; k++) {
    final c = pts[k - 1];
    final mid = (x: (c.x + pts[k].x) / 2, y: (c.y + pts[k].y) / 2);
    if (k > 1) {
      for (var s = 1; s <= 4; s++) {
        final t = s / 4;
        final u = 1 - t;
        out.add((
          x: u * u * from.x + 2 * u * t * c.x + t * t * mid.x,
          y: u * u * from.y + 2 * u * t * c.y + t * t * mid.y,
        ));
      }
    } else {
      out.add(mid);
    }
    from = mid;
  }
  out.add(pts.last);
  return out;
}

/// Cubic Bézier triples (control, control, end) after the first point.
List<MsPoint> _cubic(List<MsPoint> pts) {
  final out = <MsPoint>[pts.first];
  var k = 1;
  while (k + 2 < pts.length) {
    final p0 = out.last;
    final c1 = pts[k];
    final c2 = pts[k + 1];
    final e = pts[k + 2];
    for (var s = 1; s <= 6; s++) {
      final t = s / 6;
      final u = 1 - t;
      out.add((
        x:
            u * u * u * p0.x +
            3 * u * u * t * c1.x +
            3 * u * t * t * c2.x +
            t * t * t * e.x,
        y:
            u * u * u * p0.y +
            3 * u * u * t * c1.y +
            3 * u * t * t * c2.y +
            t * t * t * e.y,
      ));
    }
    k += 3;
  }
  // Points left over that don't make a full triple: straight on.
  for (; k < pts.length; k++) {
    out.add(pts[k]);
  }
  return out;
}
