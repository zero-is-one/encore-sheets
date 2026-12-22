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
  static const _stopEvery = math.pi / 4;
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

  /// Whether enough of the band is within [screen] (global) to take hold of.
  bool reaches(Rect screen) {
    bool within(double Function(Offset corner) along, double half) {
      final at = [
        along(screen.topLeft),
        along(screen.topRight),
        along(screen.bottomLeft),
        along(screen.bottomRight),
      ];
      const grip = 24.0;
      return at.reduce(math.min) < half - grip &&
          at.reduce(math.max) > grip - half;
    }

    final (c, d) = (centre ?? Offset.zero, direction);
    return within(offsetOf, thickness / 2) &&
        within((p) => (p.dx - c.dx) * d.dx + (p.dy - c.dy) * d.dy, length / 2);
  }

  /// [p] moved across the ruler until it's [distance] from the middle line.
  Offset across(Offset p, double distance) =>
      p - normal * (offsetOf(p) - distance);

  /// [radians], or the stop it settles on when close to one. Not wrapped,
  /// so it says how far the ruler really turned.
  static double settled(double radians) {
    final stop = (radians / _stopEvery).round() * _stopEvery;
    return (radians - stop).abs() < _stopReach ? stop : radians;
  }

  /// Turns to [radians], settling on a stop when close to one.
  void turnTo(double radians) => _put(centre, radians);

  void _put(Offset? middle, double radians) {
    centre = middle;
    // Half a turn looks the same. Rounding may leave just under one.
    final a = settled(radians) % math.pi;
    angle = math.pi - a < 1e-9 ? 0 : a;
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

/// Follows one drag of the ruler in screen coordinates: the spot under the
/// middle of the fingers stays under it, however they move and turn. (The
/// band's gesture detector sits inside its rotation, so its own deltas are
/// in the turned frame.)
class RulerDrag {
  RulerDrag(this._ruler);

  final RulerGuide _ruler;

  Offset _focal = Offset.zero;
  Offset _centre = Offset.zero;
  double _angle = 0;
  double _rotation = 0;
  int _count = 0;

  /// A new drag starts from [focal] (global) with [count] fingers.
  void start(Offset focal, int count, {double rotation = 0}) {
    _focal = focal;
    _centre = _ruler.centre ?? focal;
    _angle = _ruler.angle;
    _rotation = rotation;
    _count = count;
  }

  /// The fingers' middle is now at [focal], and they've turned by
  /// [rotation] (clockwise, radians) since the drag began. A finger landing
  /// or lifting moves the middle without the hand moving, so the drag goes
  /// on from there.
  void update(Offset focal, int count, {double rotation = 0}) {
    if (count != _count) {
      start(focal, count, rotation: rotation);
      return;
    }
    final turned = count > 1
        ? RulerGuide.settled(_angle + rotation - _rotation)
        : _angle;
    // Worked out from where the drag began, so nothing adds up to a drift,
    // and from the settled turn, so settling pivots between the fingers.
    final by = turned - _angle;
    final d = _centre - _focal;
    final (c, s) = (math.cos(by), math.sin(by));
    _ruler._put(
      focal + Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c),
      turned,
    );
  }
}

/// How one stroke follows the ruler, decided where it starts:
/// - started near an edge (or on the ruler), every point lands on that
///   edge, so the line is perfectly straight along it
/// - started in the open, points that would cross onto the ruler stop at
///   its near edge
/// Either way it's the ink's own edge that meets the ruler, as a pen's side
/// does: the stroke's middle stays half its width away.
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

  /// Where point [p] of the stroke lands, with ink reaching [reach] (screen
  /// pixels) to either side of it.
  Offset apply(Offset p, {double reach = 0}) {
    final target = _target > 0 ? _target + reach : _target - reach;
    if (onEdge) return _ruler.across(p, target);
    final d = _ruler.offsetOf(p);
    // Fenced: it may come up to the edge on its own side, no further.
    final over = target > 0 ? d < target : d > target;
    return over ? _ruler.across(p, target) : p;
  }
}
