import 'dart:math' as math;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/painting.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show Bidi;

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import 'ink_style.dart';

/// Text notes laid out as they're drawn. Sizes are in points, as on a page
/// 800 points wide, times a scale (pixels per point). A note's box is its
/// text plus a small margin either side ([inkTextInset]); a fixed box
/// ([InkStyle.boxWidth]) is at least its set size and grows to fit the
/// text, never clipping it.
class InkTextLayout {
  InkTextLayout._(this.painter, this.box, this.textAt);

  /// The text, laid out across the box's inner width so its alignment
  /// applies there.
  final TextPainter painter;

  /// The box, frame and fill included, in pixels.
  final Size box;

  /// Where the text's top-left sits in the box, in pixels.
  final Offset textAt;

  /// Each line's ink box within [box], in pixels.
  List<Rect> get lines => [
    for (final m in painter.computeLineMetrics())
      Rect.fromLTWH(
        textAt.dx + m.left,
        textAt.dy + m.baseline - m.ascent,
        // An empty line still answers a tap.
        math.max(m.width, m.height * 0.3),
        m.height,
      ),
  ];

  void dispose() => painter.dispose();
}

/// The margin inside a note's box either side of its text: about a quarter
/// of the font size.
double inkTextInset(double size) => size * 0.25;

/// Lays [text] out at [size] points times [scale] pixels per point, in its
/// face and [style]. Empty text gets a box one character wide, for the
/// note being typed. Runs right to left when the text is mostly in a
/// right-to-left script (Hebrew, Arabic).
InkTextLayout layoutInkText(
  String text,
  double size,
  Color color, [
  InkStyle style = InkStyle.plain,
  double scale = 1,
]) {
  final px = size * scale;
  final inset = inkTextInset(px);
  final ts = inkTextStyle(px, color, style);
  final tp = TextPainter(
    // Empty, a zero is measured instead: one character, one line.
    text: TextSpan(text: text.isEmpty ? '0' : text, style: ts),
    textAlign: style.align.textAlign,
    textDirection: inkTextDirection(text),
  );
  final boxW = (style.boxWidth ?? 0) * scale;
  final boxH = (style.boxHeight ?? 0) * scale;
  double inner;
  if (style.fixedBox && style.wrap) {
    inner = math.max(boxW - inset * 2, 1);
    tp.layout(minWidth: inner, maxWidth: inner);
  } else {
    tp.layout();
    inner = math.max(tp.width, style.fixedBox ? boxW - inset * 2 : 0);
    tp.layout(minWidth: inner, maxWidth: inner + 0.5);
  }
  final height = math.max(tp.height, style.fixedBox ? boxH : 0.0);
  final box = Size(inner + inset * 2, height);
  if (text.isEmpty) {
    tp.text = TextSpan(text: '', style: ts);
    tp.layout(minWidth: inner, maxWidth: inner + 0.5);
  }
  return InkTextLayout._(tp, box, Offset(inset, 0));
}

/// The text style for [style]'s face at [size]: line spacing 1 is the
/// face's own line height, and others scale it.
TextStyle inkTextStyle(double size, Color color, InkStyle style) {
  final caveat = style.font == InkStyle.plain.font;
  final weight = style.bold
      ? FontWeight.w700
      : caveat
      ? FontWeight.w500
      : FontWeight.w400;
  final slant = style.italic ? FontStyle.italic : FontStyle.normal;
  final spacing = style.lineSpacing;
  if (caveat && !style.bold && !style.italic && spacing == 1) {
    return EncoreText.hand(size: size, color: color);
  }
  try {
    final base = GoogleFonts.getFont(
      style.font,
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontStyle: slant,
    );
    if (spacing == 1) return base;
    return base.copyWith(height: _lineHeight(base) * spacing);
  } on Object {
    return EncoreText.hand(size: size, color: color);
  }
}

final _lineHeights = <(String?, FontWeight?, FontStyle?), double>{};

/// [style]'s face's own line height, as a multiple of its size.
double _lineHeight(TextStyle style) {
  final key = (style.fontFamily, style.fontWeight, style.fontStyle);
  if (_lineHeights[key] case final h?) return h;
  final tp = TextPainter(
    text: TextSpan(text: 'Hg', style: style.copyWith(fontSize: 100)),
    textDirection: TextDirection.ltr,
  )..layout();
  final h = tp.height / 100;
  tp.dispose();
  return _lineHeights[key] = h > 0 ? h : 1.25;
}

/// Right to left for text mostly in Hebrew or Arabic.
TextDirection inkTextDirection(String text) =>
    Bidi.detectRtlDirectionality(text, isHtml: false)
    ? TextDirection.rtl
    : TextDirection.ltr;

/// A note's measurements in points: its box, and each line's ink box in
/// it (for taps, which pass between the lines of a note without a fill).
typedef InkTextExtent = ({Size box, List<Rect> lines});

final _extents = <(String, double, InkStyle), InkTextExtent>{};
var _watchingFonts = false;

/// Goes up each time a face loads, so ink drawn with the old one is drawn
/// again (see `InkPictureCache`).
int get inkFontsVersion {
  _watchFonts();
  return _fontsVersion;
}

var _fontsVersion = 0;

void _watchFonts() {
  if (_watchingFonts) return;
  _watchingFonts = true;
  // A face that loads after a note was measured measures differently.
  PaintingBinding.instance.systemFonts.addListener(() {
    _fontsVersion++;
    _forgetLayouts();
  });
}

void _forgetLayouts() {
  _extents.clear();
  _lineHeights.clear();
  for (final l in _laidOut.values) {
    l.dispose();
  }
  _laidOut.clear();
}

/// Done once the faces of notes in [styles] have loaded, for drawing a
/// page just once (an export): asking for a face loads it.
Future<void> inkFontsReady(Iterable<InkStyle> styles) async {
  for (final s in {...styles}) {
    inkTextStyle(20, EncoreColors.ink, s);
  }
  try {
    await GoogleFonts.pendingFonts();
  } on Object catch (e) {
    debugPrint('A note\'s face couldn\'t be loaded: $e');
  }
  // Laid out with a stand-in while they loaded.
  _forgetLayouts();
}

/// How many laid-out notes [cachedInkText] keeps (a few pages of notes).
const _keepLaidOut = 256;

/// Notes laid out for painting, the most recently used last.
final _laidOut = <(String, double, Color, InkStyle, double), InkTextLayout>{};

/// [layoutInkText], kept between paints so a page of notes isn't laid
/// out again every frame. The layout belongs to the cache: don't dispose
/// it.
InkTextLayout cachedInkText(
  String text,
  double size,
  Color color,
  InkStyle style,
  double scale,
) {
  _watchFonts();
  final key = (text, size, color, style, scale);
  if (_laidOut.remove(key) case final hit?) return _laidOut[key] = hit;
  if (_laidOut.length >= _keepLaidOut) {
    _laidOut.remove(_laidOut.keys.first)!.dispose();
  }
  return _laidOut[key] = layoutInkText(text, size, color, style, scale);
}

/// The box and lines of a text note of [text] at [size] points, measured
/// in its face, so its box fits it in any script (a Chinese character is
/// about twice a Latin letter's width).
InkTextExtent inkTextExtent(
  String text,
  double size, [
  InkStyle style = InkStyle.plain,
]) {
  _watchFonts();
  final key = (text, size, style);
  if (_extents[key] case final e?) return e;
  if (_extents.length > 500) _extents.clear();
  InkTextExtent measured;
  try {
    final l = layoutInkText(text, size, const Color(0xFF000000), style);
    measured = (box: l.box, lines: l.lines);
    l.dispose();
  } on Object {
    final s = estimateTextSize(text, size);
    final inset = inkTextInset(size);
    final w = math.max(s.width + inset * 2, style.boxWidth ?? 0);
    final h = math.max(s.height, style.boxHeight ?? 0);
    measured = (box: Size(w, h), lines: [Offset(inset, 0) & s]);
  }
  return _extents[key] = measured;
}

/// The size of a text note's box in points (see [inkTextExtent]).
Size inkTextSize(String text, double size, [InkStyle style = InkStyle.plain]) =>
    inkTextExtent(text, size, style).box;

/// A size for [text] at [size] points without laying it out: wide
/// characters (CJK, Hangul, kana) a full em, the rest 0.6 of one.
Size estimateTextSize(String text, double size) {
  final lines = text.split('\n');
  var widest = 0.0;
  for (final line in lines) {
    var w = 0.0;
    for (final r in line.runes) {
      w += _isWide(r) ? 1.0 : 0.6;
    }
    if (w > widest) widest = w;
  }
  return Size((widest < 0.6 ? 0.6 : widest) * size, lines.length * 1.3 * size);
}

bool _isWide(int r) =>
    (r >= 0x1100 && r <= 0x11FF) || // Hangul jamo
    (r >= 0x2E80 && r <= 0x9FFF) || // CJK, kana
    (r >= 0xAC00 && r <= 0xD7A3) || // Hangul syllables
    (r >= 0xF900 && r <= 0xFAFF) ||
    (r >= 0xFF00 && r <= 0xFF60) || // full-width forms
    (r >= 0x20000 && r <= 0x3FFFF);
