import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The smallest place a finger can reliably hit: 44 × 44.
const kMinHit = 44.0;

/// Lets a small control take taps in a [minSize] square around its
/// center, without changing its size or the layout around it.
///
/// Only free space is taken: a tap on a tappable neighbour in the same
/// row, column or wrap still goes to the neighbour (plain text and icons
/// beside it may be covered), and nothing reaches
/// past the bounds of an ancestor (Flutter only hit-tests inside each
/// box). So wrap the control's OUTERMOST box: around a fixed-size
/// `SizedBox`, not inside it.
///
/// `Tap` and `PressTap` already wear one (their `minHit`).
class HitArea extends SingleChildRenderObjectWidget {
  const HitArea({
    required Widget super.child,
    this.minSize = kMinHit,
    super.key,
  });

  /// Width and height the hit area grows to; 0 turns it off.
  final double minSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderHitArea(minSize);

  @override
  void updateRenderObject(BuildContext context, RenderHitArea renderObject) =>
      renderObject.minSize = minSize;
}

/// The render object of [HitArea].
class RenderHitArea extends RenderProxyBox {
  RenderHitArea(this.minSize);

  double minSize;

  static const _edge = 0.01;

  /// How many row / column / wrap ancestors are checked for neighbours.
  static const _levels = 3;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.contains(position)) {
      return super.hitTest(result, position: position);
    }
    final child = this.child;
    if (child == null || minSize <= 0) return false;
    final dx = ((minSize - size.width) / 2).clamp(0.0, double.infinity);
    final dy = ((minSize - size.height) / 2).clamp(0.0, double.infinity);
    if (dx == 0 && dy == 0) return false;
    final area = Rect.fromLTRB(-dx, -dy, size.width + dx, size.height + dy);
    if (!area.contains(position) || _overNeighbour(position)) return false;
    // The child sees the nearest point inside itself (a box holds its
    // left and top edges, not its right and bottom ones).
    final inside = Offset(
      position.dx.clamp(0.0, size.width - _edge),
      position.dy.clamp(0.0, size.height - _edge),
    );
    if (child.hitTest(result, position: inside)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }

  /// Whether a neighbour earlier in a row, column or wrap would take a tap
  /// at [position]: those are hit-tested after this box, so this box
  /// would steal it. (Later neighbours are tested first and keep theirs;
  /// in a stack, what's underneath is fair game.)
  bool _overNeighbour(Offset position) {
    RenderObject branch = this;
    var levels = 0;
    for (var p = parent; p != null && levels < _levels; p = p.parent) {
      if (p is RenderFlex || p is RenderWrap) {
        levels++;
        final siblings = <RenderBox>[];
        var reached = false;
        p.visitChildren((c) {
          if (c == branch) reached = true;
          if (!reached && c is RenderBox && c.hasSize) siblings.add(c);
        });
        for (final s in siblings) {
          final at = MatrixUtils.transformPoint(getTransformTo(s), position);
          if (!(Offset.zero & s.size).contains(at)) continue;
          if (_takesTaps(s, at)) return true;
        }
      }
      branch = p;
    }
    return false;
  }

  /// Whether something in [box] at [at] listens for pointers (a gesture
  /// detector, or a tappable span of text). Plain text or an icon beside
  /// the control doesn't, so the hit area may spill over it.
  static bool _takesTaps(RenderBox box, Offset at) {
    final probe = BoxHitTestResult();
    if (!box.hitTest(probe, position: at)) return false;
    return probe.path.any(
      (e) => e.target is RenderPointerListener || e.target is TextSpan,
    );
  }
}
