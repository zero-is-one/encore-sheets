import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/theme/ink_colors.dart';
import '../ink/ink_model.dart';
import '../ink/ink_paint_parts.dart';

/// Everything the Text tool's options set: how new text looks (the tool's
/// settings), how the note being edited looks, or a saved favourite.
/// Sizes are in points on a page 800 wide.
@immutable
class TextLook {
  const TextLook({
    this.color = InkColors.black,
    this.opacity = 1,
    this.size = 18,
    this.font = 'Caveat',
    this.bold = false,
    this.italic = false,
    this.align = InkAlign.left,
    this.fill,
    this.border = false,
    this.borderWidth = 1,
    this.borderColor = InkColors.black,
    this.autoSize = true,
    this.wrap = true,
    this.lineSpacing = 1,
  });

  /// [item]'s look (a text note).
  factory TextLook.of(InkItem item) {
    final s = item.style;
    return TextLook(
      color: item.color,
      opacity: item.opacity,
      size: item.width,
      font: s.font,
      bold: s.bold,
      italic: s.italic,
      align: s.align,
      fill: s.fill,
      border: s.border,
      borderWidth: inkBorderWidth(item),
      borderColor: s.borderColor ?? item.color,
      autoSize: !s.fixedBox,
      wrap: s.wrap,
      lineSpacing: s.lineSpacing,
    );
  }

  static const sizes = (min: 1.0, max: 350.0);

  /// Sizes the format bar's - and + step through.
  static const sizeSteps = <double>[
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 24, 28, //
    32, 36, 42, 48, 56, 64, 72, 96, 128, 160, 200, 250, 300, 350,
  ];

  /// Fills: light tints that keep dark text readable, and white.
  static const fills = [
    Color(0xFFFFFFFF),
    Color(0xFFFEF3C7),
    Color(0xFFDCFCE7),
    Color(0xFFDBEAFE),
    Color(0xFFFCE7F3),
    Color(0xFFE5E7EB),
  ];

  /// How wide a box that isn't dragged out or fitted to text starts.
  static const boxWidth = 240.0;

  static const borderWidths = (min: 1.0, max: 30.0);
  static const lineSpacings = (min: 0.5, max: 3.0);

  final Color color;

  /// Of the text, its fill and its border together.
  final double opacity;
  final double size;
  final String font;
  final bool bold;
  final bool italic;
  final InkAlign align;

  /// Behind the text; none when null.
  final Color? fill;
  final bool border;
  final double borderWidth;
  final Color borderColor;

  /// Boxes fit their text; off, the box keeps the size it's given and
  /// grows only when the text needs more.
  final bool autoSize;

  /// In a fixed box, words wrap at its width; off, the box widens to the
  /// longest line.
  final bool wrap;
  final double lineSpacing;

  /// The style a note in this look gets; [boxWidth] and [boxHeight] (in
  /// points) are its box when it isn't auto-sized.
  InkStyle style({double? boxWidth, double? boxHeight, InkStyle? keep}) =>
      InkStyle(
        font: font,
        bold: bold,
        italic: italic,
        align: align,
        fill: fill,
        border: border,
        borderWidth: borderWidth,
        borderColor: borderColor,
        lineSpacing: lineSpacing,
        boxWidth: autoSize ? null : boxWidth,
        boxHeight: autoSize ? null : boxHeight,
        wrap: wrap,
        unknown: keep?.unknown ?? const {},
      );

  TextLook copyWith({
    Color? color,
    double? opacity,
    double? size,
    String? font,
    bool? bold,
    bool? italic,
    InkAlign? align,
    Color? Function()? fill,
    bool? border,
    double? borderWidth,
    Color? borderColor,
    bool? autoSize,
    bool? wrap,
    double? lineSpacing,
  }) => TextLook(
    color: color ?? this.color,
    opacity: opacity ?? this.opacity,
    size: size ?? this.size,
    font: font ?? this.font,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    align: align ?? this.align,
    fill: fill == null ? this.fill : fill(),
    border: border ?? this.border,
    borderWidth: borderWidth ?? this.borderWidth,
    borderColor: borderColor ?? this.borderColor,
    autoSize: autoSize ?? this.autoSize,
    wrap: wrap ?? this.wrap,
    lineSpacing: lineSpacing ?? this.lineSpacing,
  );

  Map<String, Object?> toJson() => {
    'color': color.toARGB32(),
    'opacity': opacity,
    'size': size,
    'font': font,
    'bold': bold,
    'italic': italic,
    'align': align.name,
    'fill': fill?.toARGB32(),
    'border': border,
    'borderWidth': borderWidth,
    'borderColor': borderColor.toARGB32(),
    'autoSize': autoSize,
    'wrap': wrap,
    'lineSpacing': lineSpacing,
  };

  static TextLook fromJson(Map<String, Object?> j) {
    const d = TextLook();
    Color color(String k, Color or) => j[k] is int ? Color(j[k]! as int) : or;
    double range(String k, double or, ({double min, double max}) r) =>
        ((j[k] as num?)?.toDouble() ?? or).clamp(r.min, r.max);
    return TextLook(
      color: color('color', d.color),
      opacity: range('opacity', d.opacity, (min: 0.01, max: 1)),
      size: range('size', d.size, sizes),
      font: inkFonts.contains(j['font']) ? j['font']! as String : d.font,
      bold: j['bold'] as bool? ?? d.bold,
      italic: j['italic'] as bool? ?? d.italic,
      align: InkAlign.values.asNameMap()[j['align']] ?? d.align,
      fill: j['fill'] is int ? Color(j['fill']! as int) : null,
      border: j['border'] as bool? ?? d.border,
      borderWidth: range('borderWidth', d.borderWidth, borderWidths),
      borderColor: color('borderColor', d.borderColor),
      autoSize: j['autoSize'] as bool? ?? d.autoSize,
      wrap: j['wrap'] as bool? ?? d.wrap,
      lineSpacing: range('lineSpacing', d.lineSpacing, lineSpacings),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TextLook && mapEquals(other.toJson(), toJson());

  @override
  int get hashCode => Object.hashAll(toJson().values);
}

/// A text look saved under a name (the Text tool's favourites).
typedef TextFavourite = ({String name, TextLook look});
