import 'dart:math' as math;
import 'dart:ui';

import 'ink_geometry.dart';
import 'ink_model.dart';
import 'ink_paint_parts.dart';
import 'ink_painter.dart' show inkPaint, paintParts, strokeColor;

/// The freehand stroke being drawn, painted as it grows without redoing
/// the part already drawn. Points smoothed with [reach] neighbours either
/// side are settled once [reach] more have come after them; the path
/// through settled points is built once, and only the last few points are
/// worked out again each frame. It draws exactly as the stroke will once
/// saved: smoothed as `smoothPoints`, then as `paintItem` draws it.
class LiveStroke {
  LiveStroke(this.look, this.reach);

  /// The stroke as it will be saved, but for its points, pressures and
  /// tilts: its kind, color, width, opacity and style.
  final InkItem look;

  /// How many neighbours either side each point is averaged with.
  final int reach;

  /// Smoothed points (page fractions) further points no longer move, and
  /// the same in pixels.
  final _done = <Offset>[];
  final _px = <Offset>[];

  /// What the drawing below was built for.
  Size _size = Size.zero;
  double _amount = -1;
  bool _variable = false;
  bool _tilted = false;

  /// Any tilt seen yet (a stylus that can't tilt gives 0 throughout), and
  /// how many tilts were looked at.
  bool _tiltSeen = false;
  var _tiltsRead = 0;

  /// Settled points already in the drawing.
  var _built = 1;

  /// A line of one width: its smoothed path through the settled points.
  Path _path = Path();

  /// Dashed: the settled part's dashes, how far into the dash pattern
  /// they end and where.
  Path _dashes = Path();
  double _phase = 0;
  Offset _end = Offset.zero;

  /// Varied by pressure or tilt: the settled part's runs of one shade.
  final _runs = <StrokePart>[];

  /// Paints the stroke through [points] (page fractions, two or more) on
  /// a page of [size]; [pressures] and [tilts] are empty when the stroke
  /// keeps none, else one per point. [amount] is Settings › Variable
  /// width; [tone] is the paper's.
  void paint(
    Canvas canvas,
    Size size,
    List<Offset> points,
    List<double> pressures,
    List<double> tilts,
    double amount, {
    InkTone? tone,
  }) {
    final count = points.length;
    if (count < 2) return;
    final highlighter = look.kind == InkKind.highlighter;
    while (_tiltsRead < tilts.length) {
      if (tilts[_tiltsRead++] > 0) _tiltSeen = true;
    }
    final tilt = !highlighter && tilts.length == count && _tiltSeen;
    final pressure = pressures.length == count && amount > 0;
    final variable = !look.style.dashed && (pressure || tilt);
    // Settle what more points no longer move.
    final settled = math.max(1, count - reach);
    while (_done.length < settled) {
      final n = _done.length;
      _done.add(
        n == 0 ? points.first : _average(points, n, math.min(reach, n)),
      );
    }
    Offset px(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
    if (size != _size ||
        amount != _amount ||
        variable != _variable ||
        tilt != _tilted) {
      _reset(size, amount, variable: variable, tilt: tilt);
    }
    for (var n = _px.length; n < _done.length; n++) {
      _px.add(px(_done[n]));
    }
    final d = _done.length;
    final tail = [
      for (var n = d; n < count; n++)
        px(
          count < 3 || n == count - 1
              ? points[n]
              : _average(
                  points,
                  n,
                  math.min(math.min(reach, n), count - 1 - n),
                ),
        ),
    ];
    Offset at(int n) => n < d ? _px[n] : tail[n - d];
    final k = size.width / 800;
    final w = look.width * k;
    final color = strokeColor(look, tone);
    final paint = inkPaint(look, color, tone: tone);
    if (variable) {
      addSegments(
        _runs,
        _px,
        _built,
        d,
        width: w,
        pressures: pressure ? pressures : const [],
        tilts: tilt ? tilts : const [],
        amount: amount,
        round: !highlighter,
      );
      _built = d;
      // The last run goes on with the unsettled points: a copy, so they
      // can be dropped next frame.
      final parts = [
        if (_runs.isNotEmpty) ...[
          ..._runs.take(_runs.length - 1),
          StrokePart(Path.from(_runs.last.path), alpha: _runs.last.alpha),
        ],
      ];
      for (var n = math.max(d, 1); n < count; n++) {
        final s = segmentLook(
          w,
          pressure ? pressures : const [],
          tilt ? tilts : const [],
          n,
          amount,
        );
        if (parts.isEmpty || parts.last.alpha != s.alpha) {
          parts.add(StrokePart(Path(), alpha: s.alpha));
        }
        addSegment(
          parts.last.path,
          at(n - 1),
          at(n),
          s.width,
          round: !highlighter,
        );
      }
      paintParts(canvas, parts, paint, color);
      return;
    }
    // Smoothed through the midpoints, as `smoothPath`.
    void curve(Path p, int n) {
      final a = at(n - 1);
      final mid = (a + at(n)) / 2;
      p.quadraticBezierTo(a.dx, a.dy, mid.dx, mid.dy);
    }

    final last = at(count - 1);
    if (look.style.dashed) {
      if (_built < d) {
        final piece = Path()..moveTo(_end.dx, _end.dy);
        for (var n = _built; n < d; n++) {
          curve(piece, n);
          _end = (at(n - 1) + at(n)) / 2;
        }
        final cut = dashedFrom(piece, w, _phase);
        _dashes.addPath(cut.dashes, Offset.zero);
        _phase = cut.end;
        _built = d;
      }
      final piece = Path()..moveTo(_end.dx, _end.dy);
      for (var n = d; n < count; n++) {
        curve(piece, n);
      }
      piece.lineTo(last.dx, last.dy);
      final rest = dashedFrom(piece, w, _phase).dashes;
      paintParts(
        canvas,
        [StrokePart(_dashes, width: w), StrokePart(rest, width: w)],
        paint,
        color,
      );
      return;
    }
    for (var n = _built; n < d; n++) {
      curve(_path, n);
    }
    _built = d;
    final path = Path.from(_path);
    for (var n = d; n < count; n++) {
      curve(path, n);
    }
    path.lineTo(last.dx, last.dy);
    paintParts(canvas, [StrokePart(path, width: w)], paint, color);
  }

  void _reset(
    Size size,
    double amount, {
    required bool variable,
    required bool tilt,
  }) {
    _size = size;
    _amount = amount;
    _variable = variable;
    _tilted = tilt;
    _px
      ..clear()
      ..addAll([
        for (final p in _done) Offset(p.dx * size.width, p.dy * size.height),
      ]);
    // Settled points are drawn from the first on again.
    _built = 1;
    _runs.clear();
    _dashes = Path();
    _phase = 0;
    final first = _px.firstOrNull ?? Offset.zero;
    _end = first;
    _path = Path()..moveTo(first.dx, first.dy);
  }
}

/// [pts][n] averaged with [r] neighbours either side.
Offset _average(List<Offset> pts, int n, int r) {
  var sum = Offset.zero;
  for (var k = n - r; k <= n + r; k++) {
    sum += pts[k];
  }
  return sum / (2 * r + 1).toDouble();
}
