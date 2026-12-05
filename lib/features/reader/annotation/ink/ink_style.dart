import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The faces text annotations can be set in (Google Fonts families, all
/// under the SIL Open Font License). Caveat, the handwriting face, is the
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

/// How an ink item looks beyond its colour, width and opacity: a dashed
/// pen stroke, a highlighted box, or text's face, weight, slant, fill,
/// border, line spacing and box width. Most ink is [plain].
@immutable
class InkStyle {
  const InkStyle({
    this.dashed = false,
    this.box = false,
    this.font = 'Caveat',
    this.bold = false,
    this.italic = false,
    this.fill,
    this.border = false,
    this.lineSpacing = 1,
    this.boxWidth,
  });

  static const plain = InkStyle();

  /// A pen stroke drawn in dashes.
  final bool dashed;

  /// A highlighter box: filled between the item's first and last points.
  final bool box;

  /// Text: one of [inkFonts].
  final String font;
  final bool bold;
  final bool italic;

  /// Text: the colour behind it (none when null).
  final Color? fill;

  /// Text: a frame around it, in its colour.
  final bool border;

  /// Text: lines this many times their usual distance apart.
  final double lineSpacing;

  /// Text: wraps at this width (points on a page 800 wide); null sizes the
  /// box to the text.
  final double? boxWidth;

  /// Text has padding inside a fill or border.
  bool get framed => fill != null || border;

  bool get isPlain => this == plain;

  Map<String, Object?> toJson() => {
    if (dashed) 'd': true,
    if (box) 'b': true,
    if (font != plain.font) 'f': font,
    if (bold) 'B': true,
    if (italic) 'i': true,
    'F': ?fill?.toARGB32(),
    if (border) 'r': true,
    if (lineSpacing != 1) 'h': lineSpacing,
    'w': ?boxWidth,
  };

  static InkStyle fromJson(Map<Object?, Object?>? j) {
    if (j == null || j.isEmpty) return plain;
    return InkStyle(
      dashed: j['d'] == true,
      box: j['b'] == true,
      font: j['f'] as String? ?? plain.font,
      bold: j['B'] == true,
      italic: j['i'] == true,
      fill: j['F'] is int ? Color(j['F']! as int) : null,
      border: j['r'] == true,
      lineSpacing: (j['h'] as num?)?.toDouble() ?? 1,
      boxWidth: (j['w'] as num?)?.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InkStyle &&
      other.dashed == dashed &&
      other.box == box &&
      other.font == font &&
      other.bold == bold &&
      other.italic == italic &&
      other.fill == fill &&
      other.border == border &&
      other.lineSpacing == lineSpacing &&
      other.boxWidth == boxWidth;

  @override
  int get hashCode => Object.hash(
    dashed,
    box,
    font,
    bold,
    italic,
    fill,
    border,
    lineSpacing,
    boxWidth,
  );
}
