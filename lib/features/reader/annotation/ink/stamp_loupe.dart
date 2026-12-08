import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';

/// How much the stamp magnifier enlarges the page (1.5, 2 or 3 would
/// suit; one day maybe a setting).
const loupeMagnification = 2.0;

/// The magnifier's circle, and the square box it and its tail fit in.
const loupeDiameter = 136.0;
const loupeBox = 164.0;

/// Gap between the tail's tip and the landing spot.
const loupeGap = 10.0;

/// Stamps smaller than this on screen, both ways, get the magnifier;
/// bigger ones show around the finger anyway.
const loupeMaxStamp = 80.0;

/// The finger must move this far before the magnifier follows it, so it
/// doesn't shimmer.
const loupeStep = 2.0;

/// Which corner of the magnifier's box its tail points from.
enum LoupeTail { bottomRight, bottomLeft, topRight, topLeft }

/// The magnifier's outline: a circle with a tail whose tip is the box's
/// [tail] corner. The circle sits in the opposite corner.
class LoupeShape extends ShapeBorder {
  const LoupeShape(this.tail, {this.side = BorderSide.none});

  final LoupeTail tail;
  final BorderSide side;

  /// The circle's centre and radius in [rect].
  static (Offset, double) circleIn(Rect rect, LoupeTail tail) {
    final r = rect.shortestSide * (loupeDiameter / loupeBox) / 2;
    final right = tail == LoupeTail.bottomLeft || tail == LoupeTail.topLeft;
    final bottom = tail == LoupeTail.topRight || tail == LoupeTail.topLeft;
    return (
      Offset(
        right ? rect.right - r : rect.left + r,
        bottom ? rect.bottom - r : rect.top + r,
      ),
      r,
    );
  }

  /// The tail's tip: the box's [tail] corner.
  static Offset tipOf(Rect rect, LoupeTail tail) => switch (tail) {
    LoupeTail.bottomRight => rect.bottomRight,
    LoupeTail.bottomLeft => rect.bottomLeft,
    LoupeTail.topRight => rect.topRight,
    LoupeTail.topLeft => rect.topLeft,
  };

  Path _path(Rect rect) {
    final (c, r) = circleIn(rect, tail);
    final tip = tipOf(rect, tail);
    final to = tip - c;
    final base = math.atan2(to.dy, to.dx);
    // Where the tail's two sides touch the circle.
    final spread = math.acos((r / to.distance).clamp(-1.0, 1.0));
    final a = c + Offset.fromDirection(base + spread, r);
    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(
        c.dx + r * math.cos(base - spread),
        c.dy + r * math.sin(base - spread),
      )
      ..arcTo(
        Rect.fromCircle(center: c, radius: r),
        base - spread,
        -(2 * math.pi - 2 * spread),
        false,
      )
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width / 2));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(_path(rect), side.toPaint()..strokeJoin = StrokeJoin.round);
  }

  @override
  ShapeBorder scale(double t) => LoupeShape(tail, side: side.scale(t));

  @override
  bool operator ==(Object other) =>
      other is LoupeShape && other.tail == tail && other.side == side;

  @override
  int get hashCode => Object.hash(tail, side);
}

/// Where the magnifier goes for landing spot [spot] (global), inside
/// [area]: above and left of it by default, tail bottom-right; to the
/// right when there's no room on the left (or [preferRight], for a left
/// hand, when there's room); below when there's no room above.
({Rect box, LoupeTail tail}) placeLoupe(
  Offset spot,
  Rect area, {
  bool preferRight = false,
}) {
  const reach = loupeGap + loupeBox;
  final roomLeft = spot.dx - reach >= area.left;
  final roomRight = spot.dx + reach <= area.right;
  final right = preferRight ? roomRight || !roomLeft : !roomLeft && roomRight;
  final above = spot.dy - reach >= area.top;
  final left = right ? spot.dx + loupeGap : spot.dx - reach;
  final top = above ? spot.dy - reach : spot.dy + loupeGap;
  final tail = switch ((above, right)) {
    (true, false) => LoupeTail.bottomRight,
    (true, true) => LoupeTail.bottomLeft,
    (false, false) => LoupeTail.topRight,
    (false, true) => LoupeTail.topLeft,
  };
  // A window too small for either side: keep it on screen all the same.
  return (
    box: Rect.fromLTWH(
      left.clamp(area.left, math.max(area.left, area.right - loupeBox)),
      top.clamp(area.top, math.max(area.top, area.bottom - loupeBox)),
      loupeBox,
      loupeBox,
    ),
    tail: tail,
  );
}

/// The point of the page the magnifier's circle centres on: [spot],
/// moved in from [page]'s edges so nothing beyond the page shows.
Offset loupeFocus(Offset spot, Rect page, {double scale = loupeMagnification}) {
  final half = loupeDiameter / 2 / scale;
  double clamp(double v, double lo, double hi) =>
      hi - lo < 2 * half ? (lo + hi) / 2 : v.clamp(lo + half, hi - half);
  return Offset(
    clamp(spot.dx, page.left, page.right),
    clamp(spot.dy, page.top, page.bottom),
  );
}

/// The stamp magnifier, over everything: a speech-bubble lens showing
/// the page around [spot] (global; the landing point of a stamp being
/// aimed) enlarged, with a crosshair on that point. The page, its ink,
/// the stamp's ghost and the snap guides all show in it, since it
/// magnifies what's on screen.
class StampLoupe extends StatelessWidget {
  const StampLoupe({
    required this.spot,
    required this.page,
    required this.area,
    this.preferRight = false,
    super.key,
  });

  /// The landing point, the page's rectangle and where the magnifier may
  /// go, all global.
  final Offset spot;
  final Rect page;
  final Rect area;
  final bool preferRight;

  @override
  Widget build(BuildContext context) {
    const s = loupeMagnification;
    final place = placeLoupe(spot, area, preferRight: preferRight);
    final box = place.box;
    final (circle, _) = LoupeShape.circleIn(box, place.tail);
    final focus = loupeFocus(spot, page);
    // The magnifier shows global point p at (p - box.centre - f) * s +
    // box.centre; so the circle's centre shows [focus] with this f.
    final f = focus - box.center - (circle - box.center) / s;
    final cross = (spot - box.center - f) * s + box.center - box.topLeft;
    final still = MediaQuery.disableAnimationsOf(context);
    final lens = RawMagnifier(
      size: box.size,
      magnificationScale: s,
      focalPointOffset: f,
      decoration: MagnifierDecoration(
        shape: LoupeShape(
          place.tail,
          side: BorderSide(color: EncoreColors.ink.withValues(alpha: 0.8)),
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: CustomPaint(painter: _CrossPainter(cross)),
    );
    return Stack(
      children: [
        Positioned.fromRect(
          rect: box,
          child: IgnorePointer(
            child: still
                ? lens
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 100),
                    builder: (context, t, child) =>
                        Opacity(opacity: t, child: child),
                    child: lens,
                  ),
          ),
        ),
      ],
    );
  }
}

/// A small crosshair at the landing point, in the magnifier.
class _CrossPainter extends CustomPainter {
  const _CrossPainter(this.at);

  final Offset at;

  @override
  void paint(Canvas canvas, Size size) {
    final halo = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..strokeWidth = 3;
    final line = Paint()
      ..color = EncoreColors.rose
      ..strokeWidth = 1.2;
    for (final p in [halo, line]) {
      canvas
        ..drawLine(at - const Offset(7, 0), at - const Offset(2.5, 0), p)
        ..drawLine(at + const Offset(2.5, 0), at + const Offset(7, 0), p)
        ..drawLine(at - const Offset(0, 7), at - const Offset(0, 2.5), p)
        ..drawLine(at + const Offset(0, 2.5), at + const Offset(0, 7), p);
    }
    canvas.drawCircle(at, 1.4, line);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => old.at != at;
}
