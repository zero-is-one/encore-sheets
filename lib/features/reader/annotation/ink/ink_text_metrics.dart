import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_theme.dart';
import 'ink_style.dart';

/// Text notes laid out as they're drawn: in their face (the handwriting
/// one unless [style] picks another), running right to left when the text
/// is mostly in a right-to-left script (Hebrew, Arabic). Sizes are in
/// points, as on a page 800 points wide, times [scale]; a fixed box width
/// wraps the text.
TextPainter inkTextPainter(
  String text,
  double size,
  Color color, [
  InkStyle style = InkStyle.plain,
  double scale = 1,
]) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: inkTextStyle(size, color, style)),
    textDirection: inkTextDirection(text),
  );
  final w = style.boxWidth;
  return w == null
      ? (tp..layout())
      : (tp..layout(minWidth: w * scale, maxWidth: w * scale));
}

/// The text style for [style]'s face at [size].
TextStyle inkTextStyle(double size, Color color, InkStyle style) {
  if (style.font == InkStyle.plain.font &&
      !style.bold &&
      !style.italic &&
      style.lineSpacing == 1) {
    return EncoreText.hand(size: size, color: color);
  }
  final caveat = style.font == InkStyle.plain.font;
  try {
    return GoogleFonts.getFont(
      style.font,
      fontSize: size,
      color: color,
      fontWeight: style.bold
          ? FontWeight.w700
          : caveat
          ? FontWeight.w500
          : FontWeight.w400,
      fontStyle: style.italic ? FontStyle.italic : FontStyle.normal,
      // 1 is the face's own spacing; others scale a typical 1.25.
      height: style.lineSpacing == 1 ? null : 1.25 * style.lineSpacing,
    );
  } on Object {
    return EncoreText.hand(size: size, color: color);
  }
}

/// Space between framed (filled or bordered) text and its frame, in the
/// same units as [size].
double inkTextPad(double size, InkStyle style) => style.framed ? size * 0.2 : 0;

/// Right to left for text mostly in Hebrew or Arabic.
TextDirection inkTextDirection(String text) =>
    Bidi.detectRtlDirectionality(text, isHtml: false)
    ? TextDirection.rtl
    : TextDirection.ltr;

final _sizes = <(String, double, InkStyle), Size>{};

/// The size a text note of [text] at [size] points takes, frame included,
/// measured in its face, so its box fits it in any script (a Chinese
/// character is about twice a Latin letter's width).
Size inkTextSize(String text, double size, [InkStyle style = InkStyle.plain]) {
  final key = (text, size, style);
  if (_sizes[key] case final s?) return s;
  if (_sizes.length > 500) _sizes.clear();
  Size measured;
  try {
    final tp = inkTextPainter(text, size, const Color(0xFF000000), style);
    measured = tp.size;
    tp.dispose();
  } on Object {
    measured = estimateTextSize(text, size);
    if (style.boxWidth case final w?) measured = Size(w, measured.height);
  }
  final pad = inkTextPad(size, style) * 2;
  return _sizes[key] = Size(measured.width + pad, measured.height + pad);
}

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
