import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The faces text annotations can be set in (Google Fonts families, all
/// under the SIL Open Font License, bundled in `assets/fonts/notes` so
/// every device draws them the same). Caveat, the handwriting face, is the
/// default.
const inkFonts = <String>[
  'Caveat',
  'Patrick Hand',
  'Kalam',
  'Inter',
  'Roboto',
  'Fraunces',
  'Lora',
  'Merriweather',
  'Roboto Mono',
  'Oswald',
];

/// How the lines of a text note line up, and where a new one grows from:
/// a left-aligned note starts at the tap, a centred one is centred on it,
/// a right-aligned one ends at it.
enum InkAlign {
  left,
  center,
  right;

  TextAlign get textAlign => switch (this) {
    left => TextAlign.left,
    center => TextAlign.center,
    right => TextAlign.right,
  };
}

/// How an ink item looks beyond its color, width and opacity: a dashed or
/// straight-edged pen stroke, a highlighted box, or text's face, weight,
/// slant, alignment, fill, border, line spacing and box; a shape's or
/// text's fill. Most ink is [plain].
@immutable
class InkStyle {
  const InkStyle({
    this.dashed = false,
    this.box = false,
    this.straight = false,
    this.font = 'Caveat',
    this.bold = false,
    this.italic = false,
    this.align = InkAlign.left,
    this.fill,
    this.border = false,
    this.borderWidth,
    this.borderColor,
    this.lineSpacing = 1,
    this.boxWidth,
    this.boxHeight,
    this.wrap = true,
    this.unknown = const {},
  });

  static const plain = InkStyle();

  /// A pen stroke drawn in dashes.
  final bool dashed;

  /// A highlighter box: filled between the item's first and last points.
  final bool box;

  /// A pen stroke joined point to point with straight lines, keeping its
  /// corners sharp (shapes), rather than smoothed through them.
  final bool straight;

  /// Text: one of [inkFonts].
  final String font;
  final bool bold;
  final bool italic;
  final InkAlign align;

  /// Text: the color behind it (none when null). A closed shape: the color
  /// inside it, see-through by its own alpha.
  final Color? fill;

  /// Text: a frame around it, [borderWidth] points wide (null: a width
  /// that follows the font size, as notes made before the setting had)
  /// in [borderColor] (null: the text's color).
  final bool border;
  final double? borderWidth;
  final Color? borderColor;

  /// Text: lines this many times their usual distance apart.
  final double lineSpacing;

  /// Text: a fixed box this wide (points on a page 800 wide); null sizes
  /// the box to the text (auto-size). [boxHeight] is the least height of
  /// a fixed box; it grows when the text needs more, never clipping it.
  final double? boxWidth;
  final double? boxHeight;

  /// Text in a fixed box: words wrap at the box's width ("Wrap in box");
  /// off, lines break only where typed and the box widens to the longest
  /// ("Fit text").
  final bool wrap;

  /// Saved keys this version doesn't know (written by a newer one): kept,
  /// so opening and saving a page here doesn't drop them.
  final Map<String, Object?> unknown;

  /// The box is fixed rather than fitted to the text.
  bool get fixedBox => boxWidth != null;

  bool get isPlain => this == plain;

  InkStyle copyWith({
    String? font,
    bool? bold,
    bool? italic,
    InkAlign? align,
    Color? Function()? fill,
    bool? border,
    double? Function()? borderWidth,
    Color? Function()? borderColor,
    double? lineSpacing,
    double? Function()? boxWidth,
    double? Function()? boxHeight,
    bool? wrap,
  }) => InkStyle(
    dashed: dashed,
    box: box,
    straight: straight,
    font: font ?? this.font,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    align: align ?? this.align,
    fill: fill == null ? this.fill : fill(),
    border: border ?? this.border,
    borderWidth: borderWidth == null ? this.borderWidth : borderWidth(),
    borderColor: borderColor == null ? this.borderColor : borderColor(),
    lineSpacing: lineSpacing ?? this.lineSpacing,
    boxWidth: boxWidth == null ? this.boxWidth : boxWidth(),
    boxHeight: boxHeight == null ? this.boxHeight : boxHeight(),
    wrap: wrap ?? this.wrap,
    unknown: unknown,
  );

  static const _known = {
    'd', 'b', 's', 'f', 'B', 'i', 'A', 'F', 'r', 'rw', 'rc', 'h', 'w', 'H', //
    'nw',
  };

  Map<String, Object?> toJson() => {
    ...unknown,
    if (dashed) 'd': true,
    if (box) 'b': true,
    if (straight) 's': true,
    if (font != plain.font) 'f': font,
    if (bold) 'B': true,
    if (italic) 'i': true,
    if (align != InkAlign.left) 'A': align.name,
    'F': ?fill?.toARGB32(),
    if (border) 'r': true,
    'rw': ?borderWidth,
    'rc': ?borderColor?.toARGB32(),
    if (lineSpacing != 1) 'h': lineSpacing,
    'w': ?boxWidth,
    'H': ?boxHeight,
    // Fixed boxes saved before the choice existed all wrap.
    if (!wrap) 'nw': true,
  };

  static InkStyle fromJson(Map<Object?, Object?>? j) {
    if (j == null || j.isEmpty) return plain;
    return InkStyle(
      dashed: j['d'] == true,
      box: j['b'] == true,
      straight: j['s'] == true,
      font: j['f'] as String? ?? plain.font,
      bold: j['B'] == true,
      italic: j['i'] == true,
      align: InkAlign.values.asNameMap()[j['A']] ?? InkAlign.left,
      fill: j['F'] is int ? Color(j['F']! as int) : null,
      border: j['r'] == true,
      borderWidth: (j['rw'] as num?)?.toDouble(),
      borderColor: j['rc'] is int ? Color(j['rc']! as int) : null,
      lineSpacing: (j['h'] as num?)?.toDouble() ?? 1,
      boxWidth: (j['w'] as num?)?.toDouble(),
      boxHeight: (j['H'] as num?)?.toDouble(),
      wrap: j['nw'] != true,
      unknown: {
        for (final e in j.entries)
          if (e.key is String && !_known.contains(e.key))
            e.key! as String: e.value,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InkStyle &&
      other.dashed == dashed &&
      other.box == box &&
      other.straight == straight &&
      other.font == font &&
      other.bold == bold &&
      other.italic == italic &&
      other.align == align &&
      other.fill == fill &&
      other.border == border &&
      other.borderWidth == borderWidth &&
      other.borderColor == borderColor &&
      other.lineSpacing == lineSpacing &&
      other.boxWidth == boxWidth &&
      other.boxHeight == boxHeight &&
      other.wrap == wrap &&
      mapEquals(other.unknown, unknown);

  @override
  int get hashCode => Object.hash(
    dashed,
    box,
    straight,
    font,
    bold,
    italic,
    align,
    fill,
    border,
    borderWidth,
    borderColor,
    lineSpacing,
    boxWidth,
    boxHeight,
    wrap,
    unknown.length,
  );
}
