import 'package:material_ui/material_ui.dart';

/// A line drawn while a stamp snaps, from a neighbour's middle to the
/// stamp's, in page fractions.
typedef SnapGuide = ({Offset from, Offset to});

/// Design points across a page, for distances (down it, as many as its
/// shape gives).
const _pageW = 800.0;

/// How close, in points, a stamp's middle must come to a neighbour's
/// height to sit level with it, and how far apart along the line they may
/// be.
const rowSnap = 10.0;
const rowReach = 320.0;

/// How close a stamp's middle must come to a neighbour's to line up under
/// or over it, and how far above or below it may be.
const columnSnap = 8.0;
const columnReach = 140.0;

/// Where a stamp whose middle is at [at] (page fractions) lands among
/// [others] (the middles of the page's other stamps and text): level with
/// the nearest one in its row, and lined up with the nearest one above or
/// below, when it comes close; and the guides to draw for that. [aspect]
/// is the page's width over height.
({Offset at, List<SnapGuide> guides}) snapStamp(
  Offset at,
  Iterable<Offset> others, {
  required double aspect,
}) {
  final pageH = _pageW / aspect;
  Offset? row;
  Offset? column;
  var rowBest = double.infinity;
  var columnBest = double.infinity;
  for (final o in others) {
    final dx = (o.dx - at.dx).abs() * _pageW;
    final dy = (o.dy - at.dy).abs() * pageH;
    if (dy <= rowSnap && dx <= rowReach && dx > 0.5) {
      final score = dy * 4 + dx / 10;
      if (score < rowBest) {
        rowBest = score;
        row = o;
      }
    }
    if (dx <= columnSnap && dy <= columnReach && dy > 0.5) {
      final score = dx * 4 + dy / 10;
      if (score < columnBest) {
        columnBest = score;
        column = o;
      }
    }
  }
  final to = Offset(column?.dx ?? at.dx, row?.dy ?? at.dy);
  return (
    at: to,
    guides: [
      if (row != null) (from: row, to: to),
      if (column != null) (from: column, to: to),
    ],
  );
}

/// Draws [guides] as thin amber dashes.
class SnapGuidePainter extends CustomPainter {
  const SnapGuidePainter(this.guides);

  final List<SnapGuide> guides;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xCCF5B841)
      ..strokeWidth = 1;
    for (final g in guides) {
      final a = Offset(g.from.dx * size.width, g.from.dy * size.height);
      final b = Offset(g.to.dx * size.width, g.to.dy * size.height);
      final len = (b - a).distance;
      if (len < 1) continue;
      final step = (b - a) / len;
      for (var d = 0.0; d < len; d += 8) {
        canvas.drawLine(
          a + step * d,
          a + step * (d + 4 > len ? len : d + 4),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(SnapGuidePainter old) => old.guides != guides;
}

/// A round grip at a selection's bottom-right corner (page fractions,
/// [box]), dragged to resize it. [radius] is in logical pixels.
class ResizeHandlePainter extends CustomPainter {
  const ResizeHandlePainter(this.box);

  final Rect box;

  static const radius = 9.0;

  /// Where the grip sits for [box] on a page of [size], in pixels: just
  /// past the corner of the box drawn around the selection.
  static Offset at(Rect box, Size size) =>
      Offset(box.right * size.width + 4, box.bottom * size.height + 4);

  @override
  void paint(Canvas canvas, Size size) {
    final c = at(box, size);
    canvas
      ..drawCircle(c, radius, Paint()..color = const Color(0xFFF5B841))
      ..drawCircle(
        c,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(ResizeHandlePainter old) => old.box != box;
}
