import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/pdf/page_shape.dart';
import '../stamps/stamps.dart';
import 'ink_style.dart';
import 'ink_text_metrics.dart';

/// What an ink item is.
enum InkKind { pen, highlighter, text, stamp }

/// One mark on a page, in page fractions (0–1 across and down) so it
/// stays put at any zoom. A pen or highlighter stroke has [points] (and
/// [pressures] and [tilts], 0–1, one per point, when drawn with a stylus);
/// text and stamps sit at the first point with their [text].
@immutable
class InkItem {
  const InkItem({
    required this.kind,
    required this.layer,
    required this.color,
    required this.width,
    required this.points,
    this.opacity = 1,
    this.pressures = const [],
    this.tilts = const [],
    this.text = '',
    this.style = InkStyle.plain,
  });

  final InkKind kind;

  /// Id of the layer it's on (see `ScoreLayers`).
  final int layer;
  final Color color;

  /// Line width (strokes) or font size (text, stamps), in points on a page
  /// 800 wide; scaled with the page.
  final double width;
  final double opacity;
  final List<Offset> points;
  final List<double> pressures;

  /// Stylus tilt, 0 (upright) to 1 (flat), one per point, when drawn with
  /// a stylus and Settings › Stylus › Tilt on; shades pen strokes.
  final List<double> tilts;
  final String text;

  /// Dashes, a highlighted box, or text's face and frame.
  final InkStyle style;

  bool get isStroke => kind == InkKind.pen || kind == InkKind.highlighter;

  /// A closed shape with color inside. Without an outline its [color] is
  /// fully clear.
  bool get isFilledShape => isStroke && style.fill != null && points.length > 2;

  /// The color it's seen in: its own, or a shape with no outline's fill.
  Color get shownColor =>
      isFilledShape && color.a == 0 ? style.fill!.withValues(alpha: 1) : color;

  /// Rough bounds in fractions of a Letter-shaped page: the frame saved
  /// stamps are kept in ([boundsOn] for a page of another shape).
  Rect get bounds => boundsOn(letterAspect);

  /// Rough bounds in page fractions on a page of [aspect] (width over
  /// height). Sizes are in points on a page 800 wide, so how far down the
  /// page a glyph or text reaches depends on the page's shape.
  Rect boundsOn(double aspect) {
    if (points.isEmpty) return Rect.zero;
    if (!isStroke) {
      final p = points.first;
      // A glyph, cue or framed stamp: its ink box, centred on its point.
      final e = kind == InkKind.stamp ? stampExtent(text, width) : null;
      if (e != null) {
        return Rect.fromCenter(
          center: p,
          width: e.width / 800,
          height: e.height / 800 * aspect,
        ).inflate(2 / 800);
      }
      // Text: its box, measured in its face, so it fits in any script.
      final s = inkTextSize(text, width, style);
      return Rect.fromLTWH(p.dx, p.dy, s.width / 800, s.height / 800 * aspect);
    }
    if (style.box) return Rect.fromPoints(points.first, points.last);
    var r = Rect.fromPoints(points.first, points.first);
    for (final p in points) {
      r = r.expandToInclude(Rect.fromPoints(p, p));
    }
    return r.inflate(width / 800);
  }

  InkItem onLayer(int l) => InkItem(
    kind: kind,
    layer: l,
    color: color,
    width: width,
    opacity: opacity,
    points: points,
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: style,
  );

  /// In [c]. A shape with no outline changes its fill, just as see-through.
  InkItem recoloured(Color c) => InkItem(
    kind: kind,
    layer: layer,
    color: isFilledShape && color.a == 0 ? c.withValues(alpha: 0) : c,
    width: width,
    opacity: opacity,
    points: points,
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: isFilledShape && color.a == 0
        ? style.copyWith(fill: () => c.withValues(alpha: style.fill!.a))
        : style,
  );

  InkItem withOpacity(double o) => InkItem(
    kind: kind,
    layer: layer,
    color: color,
    width: width,
    opacity: o,
    points: points,
    pressures: pressures,
    tilts: tilts,
    text: text,
    // A shape's fill keeps its share of the outline's opacity.
    style: isFilledShape && opacity > 0
        ? style.copyWith(
            fill: () => style.fill!.withValues(
              alpha: (style.fill!.a * o / opacity).clamp(0, 1),
            ),
          )
        : style,
  );

  /// Grown by [factor] around [about] (page fractions): its points spread
  /// out from there and its line width or font size grows with them.
  InkItem scaled(double factor, Offset about) => InkItem(
    kind: kind,
    layer: layer,
    color: color,
    width: width * factor,
    opacity: opacity,
    points: [for (final p in points) about + (p - about) * factor],
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: _styleScaled(factor),
  );

  /// Its style with a text box and border grown by [factor] along with
  /// the font.
  InkStyle _styleScaled(double factor) {
    if (kind != InkKind.text || factor == 1) return style;
    double? by(double? v) => v == null ? null : v * factor;
    return style.copyWith(
      boxWidth: () => by(style.boxWidth),
      boxHeight: () => by(style.boxHeight),
      borderWidth: () => by(style.borderWidth),
    );
  }

  /// A copy with the given parts changed.
  InkItem copyWith({
    Color? color,
    double? width,
    double? opacity,
    List<Offset>? points,
    String? text,
    InkStyle? style,
  }) => InkItem(
    kind: kind,
    layer: layer,
    color: color ?? this.color,
    width: width ?? this.width,
    opacity: opacity ?? this.opacity,
    points: points ?? this.points,
    pressures: pressures,
    tilts: tilts,
    text: text ?? this.text,
    style: style ?? this.style,
  );

  /// With each point put through [point] and its line width or font size
  /// multiplied by [widthBy].
  InkItem mapped(Offset Function(Offset p) point, {double widthBy = 1}) =>
      InkItem(
        kind: kind,
        layer: layer,
        color: color,
        width: width * widthBy,
        opacity: opacity,
        points: [for (final p in points) point(p)],
        pressures: pressures,
        tilts: tilts,
        text: text,
        style: _styleScaled(widthBy),
      );

  InkItem moved(Offset by) => InkItem(
    kind: kind,
    layer: layer,
    color: color,
    width: width,
    opacity: opacity,
    points: [for (final p in points) p + by],
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: style,
  );
}
