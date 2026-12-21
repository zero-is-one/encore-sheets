import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/pdf/page_shape.dart';
import '../../../../core/theme/ink_colors.dart';
import '../ink/ink_model.dart';
import '../ink/ink_shapes.dart';
import '../shape_kind.dart';

/// How the Shapes tool draws one shape: its outline and, for a closed
/// shape, what's inside it. Each [ShapeKind] has its own.
@immutable
class ShapeLook {
  const ShapeLook({
    required this.color,
    this.opacity = 1,
    this.size = 2,
    this.dashed = false,
    this.fill,
    this.fillOpacity = 0.3,
  });

  /// What [kind] looks like until it's changed: black for the marks
  /// printed music uses, red for the rest.
  ShapeLook.starting(ShapeKind kind)
    : this(color: kind.musical ? InkColors.black : InkColors.red);

  static const opacities = (min: 0.1, max: 1.0);
  static const sizes = (min: 0.5, max: 20.0);

  /// The outline's color; null draws none, only the [fill].
  final Color? color;
  final double opacity;

  /// The outline's width, in points on a page 800 wide.
  final double size;
  final bool dashed;

  /// The color inside a closed shape; none when null.
  final Color? fill;
  final double fillOpacity;

  /// How wide the outline is drawn: 0 without one.
  double get lineWidth => color == null ? 0 : size;

  ShapeLook copyWith({
    Color? Function()? color,
    double? opacity,
    double? size,
    bool? dashed,
    Color? Function()? fill,
    double? fillOpacity,
  }) => ShapeLook(
    color: color == null ? this.color : color(),
    opacity: opacity ?? this.opacity,
    size: size ?? this.size,
    dashed: dashed ?? this.dashed,
    fill: fill == null ? this.fill : fill(),
    fillOpacity: fillOpacity ?? this.fillOpacity,
  );

  /// [kind] dragged from [a] to [b] (page fractions) in this style, on a
  /// page of [aspect] (width over height). Shapes keep their corners sharp:
  /// boxes, hairpins.
  InkItem ink(
    ShapeKind kind,
    Offset a,
    Offset b, {
    int layer = 0,
    double aspect = letterAspect,
  }) => InkItem(
    kind: InkKind.pen,
    layer: layer,
    // Without an outline: the fill's color, fully clear.
    color: color ?? (fill ?? InkColors.red).withValues(alpha: 0),
    width: size,
    opacity: opacity,
    points: shapePoints(kind, a, b, aspect: aspect),
    style: InkStyle(
      straight: true,
      dashed: dashed,
      fill: kind.closed ? fill?.withValues(alpha: fillOpacity) : null,
    ),
  );

  Map<String, Object?> toJson() => {
    'color': color?.toARGB32(),
    'opacity': opacity,
    'size': size,
    'dashed': dashed,
    'fill': fill?.toARGB32(),
    'fillOpacity': fillOpacity,
  };

  static ShapeLook _fromJson(ShapeKind kind, Map<String, Object?> j) {
    final d = ShapeLook.starting(kind);
    Color? color(String k) => j[k] is int ? Color(j[k]! as int) : null;
    double size(String k, double or, ({double min, double max}) r) =>
        ((j[k] as num?)?.toDouble() ?? or).clamp(r.min, r.max);
    final fill = kind.closed ? color('fill') : null;
    return ShapeLook(
      // Never neither: it would draw nothing.
      color: color('color') ?? (fill == null ? d.color : null),
      opacity: size('opacity', d.opacity, opacities),
      size: size('size', d.size, sizes),
      dashed: j['dashed'] as bool? ?? d.dashed,
      fill: fill,
      fillOpacity: size('fillOpacity', d.fillOpacity, opacities),
    );
  }

  /// The changed shapes' styles in saved settings [j]. Settings from when
  /// every shape shared one style give each shape that style, if it was
  /// ever changed.
  static Map<ShapeKind, ShapeLook> allFromJson(Map<String, Object?> j) {
    if (j['shapes'] case final Map<Object?, Object?> saved) {
      return {
        for (final k in ShapeKind.values)
          if (saved[k.name] case final Map<Object?, Object?> m)
            k: _fromJson(k, m.cast()),
      };
    }
    final shared = {
      'color': j['shapeColor'] ?? InkColors.red.toARGB32(),
      'opacity': j['shapeOpacity'] ?? 1,
      'size': j['shapeSize'] ?? 2,
    };
    if (shared['color'] == InkColors.red.toARGB32() &&
        shared['opacity'] == 1 &&
        shared['size'] == 2) {
      return {};
    }
    return {for (final k in ShapeKind.values) k: _fromJson(k, shared)};
  }

  @override
  bool operator ==(Object other) =>
      other is ShapeLook &&
      other.color == color &&
      other.opacity == opacity &&
      other.size == size &&
      other.dashed == dashed &&
      other.fill == fill &&
      other.fillOpacity == fillOpacity;

  @override
  int get hashCode =>
      Object.hash(color, opacity, size, dashed, fill, fillOpacity);
}
