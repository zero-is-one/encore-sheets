import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The edges of the screen the annotation rail can sit against. It stands
/// upright at the [left] and [right] and lies flat along the [top] and
/// [bottom].
enum RailEdge {
  left(Axis.vertical),
  right(Axis.vertical),
  top(Axis.horizontal),
  bottom(Axis.horizontal);

  const RailEdge(this.axis);

  /// The way the rail runs at this edge.
  final Axis axis;

  /// The rail's place (as `RailPrefs.at`) at this edge, [along] it from 0
  /// (its top or left end) to 1.
  Offset at(double along) => switch (this) {
    left => Offset(0, along),
    right => Offset(1, along),
    top => Offset(along, 0),
    bottom => Offset(along, 1),
  };
}

/// Where the rail would land if its grip were let go now: at [edge],
/// [along] it, covering [rect].
@immutable
class RailDrop {
  const RailDrop({required this.edge, required this.along, required this.rect});

  final RailEdge edge;
  final double along;
  final Rect rect;

  /// How near an edge the finger must be to drop the rail there.
  static const reach = 90.0;

  /// How far the finger must have gone toward an edge that would turn the
  /// rail. The grip of a long rail always sits near a corner: without
  /// this, sliding it along one edge would turn it onto the next.
  static const turnAfter = 24.0;

  /// Dropped this close to the middle of an edge, a turned rail takes it.
  static const _middle = 0.16;

  /// The drop for a finger at [finger] that took the grip at [from], or
  /// null away from the edges (the rail floats where it's left).
  ///
  /// The rail runs along [axis] at [at], is [length] long with nothing
  /// scrolled away and [thickness] across, and moves in [area] less
  /// [insets]. [turned] is its size once it lies the other way, when that
  /// isn't as long and as thick.
  static RailDrop? find({
    required Offset finger,
    required Offset from,
    required Size area,
    required EdgeInsets insets,
    required Axis axis,
    required Offset at,
    required double length,
    required double thickness,
    Size? turned,
  }) {
    final moved = finger - from;
    // Each edge, how far the finger is from it, and how far it has gone
    // toward it.
    final near =
        [
            (RailEdge.left, finger.dx, -moved.dx),
            (RailEdge.right, area.width - finger.dx, moved.dx),
            (RailEdge.top, finger.dy, -moved.dy),
            (RailEdge.bottom, area.height - finger.dy, moved.dy),
          ]
          ..removeWhere(
            (e) => e.$2 >= reach || (e.$1.axis != axis && e.$3 < turnAfter),
          )
          ..sort((a, b) => a.$2.compareTo(b.$2));
    if (near.isEmpty) return null;

    final edge = near.first.$1;
    final inner = insets.deflateSize(area);
    final flat = edge.axis == Axis.horizontal;
    final other = edge.axis == axis ? null : turned;
    final size = other != null
        ? Size(
            math.min(other.width, inner.width),
            math.min(other.height, inner.height),
          )
        : flat
        ? Size(math.min(length, inner.width), thickness)
        : Size(thickness, math.min(length, inner.height));
    final room = Size(
      math.max(0, inner.width - size.width),
      math.max(0, inner.height - size.height),
    );
    final double along;
    if (edge.axis == axis) {
      along = flat ? at.dx : at.dy;
    } else {
      // Flat, its middle goes under the finger; upright, its grip.
      final space = flat ? room.width : room.height;
      final start = flat
          ? finger.dx - insets.left - size.width / 2
          : finger.dy - insets.top - size.width / 2;
      final f = space > 0 ? (start / space).clamp(0.0, 1.0) : 0.5;
      along = (f - 0.5).abs() < _middle ? 0.5 : f;
    }
    final place = edge.at(along);
    final corner = Offset(
      insets.left + room.width * place.dx,
      insets.top + room.height * place.dy,
    );
    return RailDrop(edge: edge, along: along, rect: corner & size);
  }

  @override
  bool operator ==(Object other) =>
      other is RailDrop &&
      other.edge == edge &&
      other.along == along &&
      other.rect == rect;

  @override
  int get hashCode => Object.hash(edge, along, rect);
}
