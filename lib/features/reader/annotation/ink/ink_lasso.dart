import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import 'ink_geometry.dart' show lineMeets;
import 'ink_model.dart';

/// Whether [p] lies inside the closed outline [loop] (even-odd rule).
bool insideLoop(Offset p, List<Offset> loop) {
  var inside = false;
  for (var a = 0, b = loop.length - 1; a < loop.length; b = a++) {
    final pa = loop[a];
    final pb = loop[b];
    if ((pa.dy > p.dy) != (pb.dy > p.dy) &&
        p.dx < (pb.dx - pa.dx) * (p.dy - pa.dy) / (pb.dy - pa.dy) + pa.dx) {
      inside = !inside;
    }
  }
  return inside;
}

/// Whether a lasso drawn along [loop] (page fractions, closed back to its
/// start) takes [i] on a page of [aspect]: a hand-drawn stroke when any of
/// its points is inside, text, stamps and boxes when their middle is.
bool lassoTakes(InkItem i, List<Offset> loop, double aspect) {
  if (loop.length < 3 || i.points.isEmpty) return false;
  if (i.isStroke && !i.style.box) {
    return i.points.any((p) => insideLoop(p, loop));
  }
  return insideLoop(i.boundsOn(aspect).center, loop);
}

/// Whether [box] (page fractions), dragged out by Select or the eraser,
/// touches [i] on a page of [aspect]: a line only where it runs, not the
/// paper inside its curve.
bool boxTouches(InkItem i, Rect box, double aspect) =>
    !i.isStroke || i.style.box || i.isFilledShape
    ? box.overlaps(i.boundsOn(aspect))
    : lineMeets(box, i.points);

/// The lasso drawn while selecting: its outline so far, closed back to
/// where it began, over an amber tint.
class LassoPainter extends CustomPainter {
  const LassoPainter(this.points, this.count, {super.repaint});

  /// In page fractions.
  final List<Offset> points;

  /// How many points there were when painted: the list grows in place.
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path()
      ..addPolygon([
        for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
      ], true);
    canvas
      ..drawPath(path, Paint()..color = const Color(0x1FF5B841))
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round
          ..color = EncoreColors.amber,
      );
  }

  @override
  bool shouldRepaint(LassoPainter old) => old.count != count;
}
