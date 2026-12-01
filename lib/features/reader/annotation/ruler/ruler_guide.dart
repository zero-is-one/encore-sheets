import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The on-screen ruler while marking up: where it sits and how it's
/// turned, in screen (global, logical pixel) coordinates, so it stays put
/// over whichever page is under it. Strokes that start near an edge lock
/// to it; strokes that start in the open stop at it ([RulerLock]).
class RulerGuide extends ChangeNotifier {
  /// Middle of the ruler; null until it's first shown (then it's put in
  /// the middle of the screen).
  Offset? centre;

  /// Turn in radians (0 is level).
  double angle = 0;

  /// Width of the band, and its length (long enough to cross any screen).
  static const thickness = 88.0;
  static const length = 4000.0;

  /// How close to an edge a stroke must start to lock to it.
  static const snap = 28.0;

  /// Angles it settles on when turned close to them (level, 45°, upright).
  static const _stops = [0.0, math.pi / 4, math.pi / 2, 3 * math.pi / 4];
  static const _stopReach = 2.5 * math.pi / 180;

  Offset get direction => Offset(math.cos(angle), math.sin(angle));
  Offset get normal => Offset(-math.sin(angle), math.cos(angle));

  /// Signed distance of [p] from the middle line, along [normal].
  double offsetOf(Offset p) {
    final c = centre ?? Offset.zero;
    final d = p - c;
    final n = normal;
    return d.dx * n.dx + d.dy * n.dy;
  }

  /// [p] moved across the ruler until it's [distance] from the middle line.
  Offset across(Offset p, double distance) =>
      p - normal * (offsetOf(p) - distance);

  void moveBy(Offset delta) {
    centre = (centre ?? Offset.zero) + delta;
    notifyListeners();
  }

  /// Turns to [radians], settling on a stop when close to one.
  void turnTo(double radians) {
    var a = radians % math.pi;
    for (final s in [..._stops, math.pi]) {
      if ((a - s).abs() < _stopReach) a = s % math.pi;
    }
    angle = a;
    notifyListeners();
  }

  /// Tilt shown on the ruler, in whole degrees from level: −89 to 90,
  /// positive when it rises to the right (counter-clockwise on screen),
  /// 90 when upright. Nearly level reads as a small number either way.
  int get degrees {
    // [angle] turns clockwise on screen (y points down), so negate it.
    var d = (-angle * 180 / math.pi).round() % 180;
    if (d > 90) d -= 180;
    return d;
  }

  /// The turn the angle label takes inside the turned band so that it
  /// reads upright on screen at any angle: it undoes the band's.
  static double labelTurn(double angle) => -angle;

  void placeAt(Offset middle) {
    centre = middle;
    notifyListeners();
  }
}

/// Follows one drag of the ruler in screen coordinates, so the ruler moves
/// with the fingers whatever its angle. (The band's gesture detector sits
/// inside its rotation, so its own deltas are in the turned frame.)
class RulerDrag {
  Offset? _last;
  int _count = 0;

  /// How far the ruler moves now that the fingers' middle is at [focal]
  /// (global), with [count] fingers down. A finger landing or lifting
  /// moves the middle without the hand moving, so that step is skipped.
  Offset step(Offset focal, int count) {
    final last = _last;
    final same = count == _count;
    _last = focal;
    _count = count;
    return last == null || !same ? Offset.zero : focal - last;
  }

  /// A new drag starts from [focal] with [count] fingers.
  void start(Offset focal, int count) {
    _last = focal;
    _count = count;
  }
}

/// How one stroke follows the ruler, decided where it starts:
/// - started near an edge (or on the ruler), every point lands on that
///   edge, so the line is perfectly straight along it
/// - started in the open, points that would cross onto the ruler stop at
///   its near edge
class RulerLock {
  RulerLock._(this._ruler, this._target, {required this.onEdge});

  /// The lock for a stroke starting at [p] (global coordinates).
  factory RulerLock.start(RulerGuide ruler, Offset p) {
    const half = RulerGuide.thickness / 2;
    final d = ruler.offsetOf(p);
    final side = d < 0 ? -1.0 : 1.0;
    final onEdge = d.abs() < half + RulerGuide.snap;
    return RulerLock._(ruler, side * half, onEdge: onEdge);
  }

  final RulerGuide _ruler;

  /// The edge's distance from the middle line (signed).
  final double _target;

  /// The stroke runs along the edge (otherwise it's only fenced off).
  final bool onEdge;

  /// Where point [p] of the stroke lands.
  Offset apply(Offset p) {
    if (onEdge) return _ruler.across(p, _target);
    final d = _ruler.offsetOf(p);
    // Fenced: it may come up to the edge on its own side, no further.
    final over = _target > 0 ? d < _target : d > _target;
    return over ? _ruler.across(p, _target) : p;
  }
}
